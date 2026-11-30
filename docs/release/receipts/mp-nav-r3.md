# mp-nav r3 — navigation, app-style (receipt)

Brief: `origin/design/handoff-r2:docs/briefs/round3-1127.md` (OWNER RULE + OWNER RULE 2). MP source: `origin/mp-source:chengyinhub-xcx`.
Branch `mp/r3-nav` from `origin/ui/combined-r7`. Not compiled (no Swift toolchain here); every member used already exists in the repo.

One native pattern: tab roots = `NavigationStack` + large top-left title (`cyRootHeader` / `.large`); pushed pages = inline title;
MP popups / half-screens = `.sheet` with detents; full-screen only for camera, game and map play (and photo/pass viewers).

## Pattern fixes

| # | where | before | after |
|---|---|---|---|
| P1 | App/HomeFeedView.swift (首页 root) | inline transparent bar over the banner, logo leading, list bled under the status bar (mp-home r3) | large top-left 首页 (`appNavigationTitle("homeFeed.title")` + `.large`); banner → greeting → … stay in MP order under it (OWNER RULE 2 correction of the 13:34 note) |
| P2 | App/NativeR2/MapHome/RoamMapHomeSheet.swift (漫游 root panel) | inline 漫游 | `cyRootHeader(.roam)` large title like the other four roots; peek height 120 → 172 pt (RoamMapHomeModel.swift) so title + search fit |
| P3 | App/PublishingManagementViews.swift:107 (我的项目, pushed) | `.large` on a pushed page | `.inline` |
| P5 | App/SessionMessagingEntry.swift:73 (消息 bell on every tab root) | push kept the tab bar, while 我的 → 消息 hid it | `.cyPushedChrome()` like every other L2 push |
| P6 | App/DiscoveryTemplateBrowserView.swift:112/137/145 (发布 root: 搜索, 发布 +, inbox) | pushes without the shared pushed chrome | `.cyPushedChrome()` |
| P7 | App/WelcomeView.swift (我的 root, signed out) | inline bar, no title | `cyRootHeader(.mine)` large 我的 (launch welcome keeps its untitled inline bar) |
| P8 | App/SquareBrowserView.swift:118 (动态, sheet/pushed page) | `.large` | `.inline` |
| P4 | 48 pushed / sheet titles in 37 files (IM location/route/map/voice, channel views, friend home/directory, blacklist, webhook logs, template authoring/sample/config, play task/tools/advanced, journey questions, city finish summary, discovery topic preview, enrollment …) | no display mode → inherited the large title when pushed from a tab root | explicit `.navigationBarTitleDisplayMode(.inline)` |

Audited, unchanged (allowed by the rule): hidden nav bar only in live roam / free-explore map / finish report (game & map play) and the story walking author (story-flow, out of scope); full-screen covers only for cameras/scanners, live roam, city board, game finish/cast, ticket pass presentation and photo viewers.

## MP edge → native control

| MP edge (from → to) | MP control | native control | status |
|---|---|---|---|
| pages/index/index → pages/activity/list/index (banner 和朋友报名活动, `openHomeActionBanner` navigateTo) | 首页 hero banner `activity_list` (+ ⋯ menu 官方活动) | was `.cySheet` + 关闭 → now `navigationDestination(isPresented:)` push, inline 官方活动 (App/SessionHomeFeedView.swift) | fixed |
| pages/index/index → pages/club/apply/index (banner 成为俱乐部, navigateTo) | 首页 hero banner `club_apply` | was sheet + 关闭 → push of `MPReviewedPageScreen("pages/club/apply/index")` | fixed |
| pages/index/index → pages/merchant/apply/index (banner 成为商家) | banner `merchant_apply` | merchant, out of scope (hidden in Release) | n/a |
| pages/roam/index → pages/searchmap/index (navigateTo) | 首页 toolbar map button / hero map (same search page) | was sheet + 关闭 → push of `SessionLinkedSearchView(startsOnMap:)` | fixed |
| pages/index/index → pages/topic/index/index (goTopic / goRecoHero, navigateTo) | feed / 编辑精选 cards → `router.pushHome(.topic)` | push, inline | OK |
| pages/index/index → play-activity-detail (goActivity → openScene) | 附近活动 / 即将上线 / 活动 cards → `router.pushHome(.activity)` | push | OK |
| pages/index/index → pages/member/index/index (goUser, switchTab) | hero avatar | switches to the 我的 tab | OK |
| pages/roam/index → subpackageRoam/nearby/index (navigateTo) | 漫游 panel 组队地图 | was a sheet stacked over the map panel → `model.push(.nearbyTeams)` inside the panel stack (RoamMapHomeSheet.swift) | fixed |
| pages/roam/index → subpackageRoam/my-teams/index (navigateTo) | 漫游 panel 我的队伍 | was a sheet → `model.push(.myTeams)` | fixed |
| pages/roam/index → nearby team page | place card 查看队伍 / card team rows | was a sheet → `model.push(.team(id))` (RoamMapHomePlaceCard.swift); matches MP roam entry-sheet `entrySheetView=='team'` with 返回 (wxml:19) | fixed |
| pages/roam/index → pages/activity/official-detail, pages/topic/index/index | 漫游 panel event / place cards | `model.push(.event)` in panel | OK |
| pages/roam/index → subpackageRoam/official-routes/index | 官方路线 | `model.push(.officialRoutes)` | OK |
| pages/roam/index → subpackageRoam/history, citystamp, badge-wall, stamp-camera, tools/* | 漫游护照与工具 | MP has no hub: each is its own navigateTo page. Native groups them in one 漫游护照与工具 sheet (presentedAsSheet, pushes inside); stamp camera full-screen. Kept (owner Q9 map home); flagged for the coordinator | open |
| pages/talent/list/index → pages/club/detail/index (navigateTo) | 俱乐部 row → `navigationDestination(item:)` + hero | push | OK |
| pages/talent/list/index → subpackageB/pages/im/list/index | toolbar 消息 bell | push (now with pushed chrome, P5) | fixed |
| pages/talent/list/index → subpackageMember/market/passes/index | 帖文 tab 通行证 card → `NavigationLink` | push | OK |
| pages/template/index → pages/search2/index (goSearch, navigateTo) | 发布 root 搜索全部 | push (pushed chrome added, P6) | fixed |
| pages/template/index → subpackageB/pages/im/list/index (tpl-bell) | 发布 root bell | push | OK |
| profile (pages/member/index) → subpackageMember/market/passes/index (票夹, navigateTo) | 我的 票夹 → pass sheet → 打开票夹 | wallet was a second sheet → `navigationDestination` push, `isPushed: true`, no close (AccountView.swift) | fixed |
| profile → pages/shezhi/shezhi (navigateTo) | 我的 top-right 设置 | push since 23:xx (`SettingsView(isPushed: true)`, guide hand-off on pop) | fixed |
| profile → subpackageMember/points-history, assetcenter/earnings (钱包), stamp-album, badge-wall, im/list | 我的 rows | `navigationDestination(isPresented:)` pushes with pushed chrome | OK |
| profile → points help (MP popup) | 积分 ⓘ | `.cySheet` with `[.medium, .large]` detents | OK |
| pages/topic/index/index → subpackageMember/signup/index (票, navigateTo) | topic bottom bar 我的票 | was `.cySheet` half/full → `navigationDestination(isPresented: $showingTickets)` push, wallet host `isPushed: true` (no close), pushed chrome; the bar hero modifier is a pass-through since native r2, so nothing depended on the sheet | fixed |
| pages/topic/index/index → pages/topic/pricing/index (navigateTo) | topic bar 定价 (owner) | was a sheet with its own NavigationStack → push of `PublisherPricingView` with pushed chrome; its post-confirm `dismiss()` now pops back like MP index.js:451 `navigateBack` | fixed |
| pages/topic/index/index → pages/play/index (navigateTo) | topic bar 开始 | `navigationDestination(isPresented: $showingPlay)` push | OK |
| pages/topic/index/index → session picker / self-play form (MP popups) | topic bar 选择场次 / 自己玩 | sheets with `[.half, .full]` detents | OK |
| pages/club/detail/index → member list (MP `expandMembers`, in-page) | 查看成员 | sheet `[.medium, .large]` | OK |
| pages/club/detail/index → settings panel (MP cset popup, wxml:663-797) | toolbar gear | sheet `[.medium, .large]`; rows push the MP pages (customers / enroll / event-ops / roles / settlement) | OK |
| pages/roam/index → pages/userinfo/userinfo, subpackageB/pages/im/chat (runnerOpenProfile / runnerSayHi, navigateTo) | 漫游工具 runner row → RoamRunnerDetailView 看 TA 的漫游 / 打个招呼 | `NavigationLink` + `navigationDestination(item:)` pushes (RoamRunnerDetailView.swift) | OK (re-scan 11-27 pm) |
| pages/topic/index/index → subpackageRoam/my-teams (openTeamLobby), pages/club/detail + pages/userinfo (onLineupTap), subpackageMember/market/pass (onCheckoutPass) | 组队 card, lineup rows, self-play checkout pass rows | `NavigationLink` pushes (TopicTeamsCard.swift:37, TopicXcxSections.swift:584, MPPassEntries.swift:111 inside the checkout sheet stack) | OK |
| pages/topic/index/index → pages/publish/fabu (owner 编辑, navigateTo) | topic bar 编辑 (owner, productType 2) | full-detent sheet with its own stack: an editor with discard state, kept modal like every native editor (OWNER RULE 2 popups vs pages); flagged, not changed | done (B lane: push + system back, test_mp_nav_topic_editor_push.py) |
| pages/activity/official-detail → pages/roam/index (goRoam, switchTab + globalData eventId) | 去漫游完成 / 去点亮 | `RoamOfficialEventHandoff.hand(eventID:missionCode:)` then `rootTabSwitch(.roam)` (OfficialOrganizerConsoleView.swift:589/629) | OK |
| pages/activity/list → official-mine / official-inbox (goMine / goInbox, navigateTo) | 我发布的 / 邀约 (top-right, no WeChat capsule) | `NavigationLink` pushes (OfficialEventsBrowserView.swift:82/86) | OK |
| pages/club/detail → badges / notify / governance / coop list / customer-detail / club topic-detail / userinfo (navigateTo) | club page rows and settings rows | `NavigationLink` / `navigationDestination` pushes (ClubDetailView.swift:197-474); 成员 stays a sheet (MP in-page expand) | OK |
| pages/play/index → subpackageP3/pages/badge-3d (openBadge3d) | — | MP `openBadge3d` is bound in no `.wxml` (dead in MP), so the unrouted badge-3d page below is correct | n/a |

## External entries → MP page (deep links, universal links, notifications, widgets, Siri)

MP: a page opened from outside (share card, subscribe message, scan) launches as the first page with a home button back to
`pages/index/index`; a tabBar page opens with `switchTab`. Native intake: `onOpenURL` / `onContinueUserActivity` /
`UNUserNotificationCenterDelegate` tap / island tap / App Intents → `AppSession.receiveNativeIntent` → `NativeEntryPresentation`.

| entry | before | after (mp-nav r3) | status |
|---|---|---|---|
| `chein://mp/<page>`, verified universal link, notification `page` payload, foreground island tap, widget / Live Activity `chein://mp/…` URLs, Siri 继续故事 / 打开城市护照 — any page with a native player screen (`MPParityRoute`) | root `.sheet` over the tabs with a 关闭 button | `HomeLanding.page`: entry dismissed, 首页 selected, page pushed as the only page above the 首页 root with pushed chrome; system back returns to 首页 = MP home button (App/QuestifyApp.swift `landNativeEntryOnHome`, App/SessionHomeFeedView.swift `openHomeLanding`) | fixed |
| public topic universal link (`.content(.topic)`, MP `pages/topic/index/index`) | sheet + 关闭 | pushed `.topic(id)` on 首页 (same detail + hero fallback as a feed tap) | fixed |
| tabBar pages `pages/index/index`, `pages/roam/index`, `pages/template/index`, `pages/talent/list/index`, `pages/member/index/index` (Siri 开始漫游, widget 俱乐部 link) | a second copy of the tab root inside the sheet (own NavigationStack; 首页 only had a hand-off) | `HomeLanding.tab`: selects the tab, pushes nothing (MP `switchTab`, app.json tabBar list) | fixed |
| `chein://ticket/<id>`, `chein://club/<id>`, `chein://roam/go`, referral / gift / seat | already resolved on the owning tab (`replayDeepLink`) | unchanged | OK |
| merchant pages, team / merchant invitations, door, badge showroom, unsupported route error | entry sheet | unchanged: invitation / door are MP landing flows with their own sign-in step; merchant out of scope (keeps its discard confirmation); errors keep 返回首页 | OK |
| link arrives while consent gate or a tab-level sheet (设置, 合作, 票夹) is open | sheet stacked on top | waits, like chein:// links, until the gate / sheet closes, then lands (`onChange` of `hasBlockingSheet` / `consentActive`) | fixed |
| signed-out launch from a link | sheet over Welcome | `browsingAsGuest = true` (same as the error view's 返回首页), page keeps its own sign-in gate | fixed |
| local play-window reminder (PlayAdvancedView 提醒我, `AppleLocalReminderProvider`) | userInfo had no `page` key, so a tap only opened the app where it was | adds `page = pages/topic/index/index?id=<topicID>` (topic id from the reminder identifier `activityID.topicID.nodeID`); the tap routes through `MPNotificationTapRouter` and lands as the topic pushed on 首页 like a subscribe-message page | fixed |
| `pages/talent/list/index?tab=feed` (帖文 share card, MP index.js:289-290 onLoad) | switched to 俱乐部 but stayed on the 俱乐部 top tab | switches to 俱乐部 and selects the 帖文 top tab via `ClubHomeView.requestedTopTab` (applied once, cleared; QuestifyApp `deepLinkClubTopTab`); `?tab=club` selects 俱乐部 | fixed |
| City local notifications (保护结束提醒 / 保护还剩 1 小时 with 开护盾 action / 今天收租 20:00 / 被拿走; App/CityKit/CityNotifications.swift) | no `page` in userInfo: a tap only opened the app where it was | `page = pages/roam/index` on all four: the tap routes through `MPNotificationTapRouter` → `HomeLanding.tab(.roam)` (MP `switchTab`; the City board is a 漫游 map mode, no MP page of its own) | fixed |

## Exits from landed pages (re-scan 11-27 18:10)

Since links / notifications land as a push on 首页 (`HomeLanding`), a page's "leave" action can no longer rely on `session.dismissNativeEntry()` alone: the entry is already cleared, so those buttons did nothing.

| MP page → exit | MP | before | after (App/MPReviewedPageScreen.swift) | status |
|---|---|---|---|---|
| subpackageRoam/session/index?shareToken → 去漫游 (shared footprint) | session/index.js:593 `goRoam` = `switchTab /pages/roam/index` | only `dismissNativeEntry()`: dead button on the landed push | `leaveForTab(.roam)`: clear entry, pop the page (`dismiss`), select 漫游; button hidden where no tab switch exists | fixed |
| pages/play/circle/index (missing topicId) → 返回首页 | circle/index.js:84 `reLaunch /pages/index/index` | only `dismissNativeEntry()`: dead | `leaveForTab(.home)`: pops back to the 首页 root | fixed |
| pages/square/list/index → toolbar 关闭 | navigateTo page, system back | a 关闭 in `.cancellationAction` that only cleared the (already cleared) entry sheet | no 关闭 (`onClose: nil`, `SessionSquareBrowserView.onClose` is optional now); pushed page keeps system back like every L2 page | fixed |
| pages/square/list/index → 登录 | goes to sign-in | `onSignIn: {}` (dead) | `signIn()` = clear entry + 我的 tab, same as the other landed pages | fixed |
| pages/coop/list/index → 关闭 (link, and the coop subscribe-message tap `.coopList`) | navigateTo page, system back | same dead 关闭 (MPReviewedPageScreen + SubscribeMessageTapScreens.swift:21) | `onClose: nil`: system back on the push; list content unchanged (mp-activity owns it) | fixed |

## IM chat cards → MP pages (re-scan 11-27 hourly)

MP `subpackageB/pages/im/chat/system-card-target.js` + `index.js` `onCardTap` / `_openGenericCard`: a system (senderId 0) generic card or button whose action is `/pages/activity/detail/index?id=`, `/pages/topic/index/index?id=` or `/pages/square/detail/index?id=` navigateTo's that page; a system text notice (`CLUB_CAMPAIGN` / `ACTIVITY_CANCELLED` extraJson) opens `pages/activity/detail/index?id=<activityId>`.

| MP edge | before | after | status |
|---|---|---|---|
| chat system card / button → `pages/activity/detail/index?id=` | `IMCardAction` only read the legacy `/topic/<id>` form, so the MP path was `.unsupported`: the answer was hidden (or a dead 查看详情 with a bcId) | `IMCardDestination.activity` (Core/IMExpandedContracts.swift via `IMSystemCardTarget.openURL`) → `MessagingCardRoute.activity` push of `MPReviewedPageScreen` above the chat (MessagingHistoryView.swift, message detail too) | fixed |
| chat system card → `pages/square/detail/index?id=` | same, hidden | `.squarePost` → pushed square detail | fixed |
| chat system card → `pages/topic/index/index?id=` | same, hidden | `.topic(id)` → pushed topic detail (existing route) | fixed |
| chat activity notice (msgType 1, `activityNoticeUrl`) | plain notice, no way to the activity | one answer 查看活动 / View event (`im.full.viewActivity`) under the notice → pushed activity detail | fixed |
| non-system sender with an MP path | — | stays `.unsupported` (MP opens page paths only for senderId 0) | OK |
| `/subpackageMember/coupon-wallet/index` | recognized, refused (L5 money surface) | opens 我的优惠券 since row (36) (11-30 run) | fixed (36) |
| review result 查看原单 (`onCurrentCard` → `originalUrl`) | review sheet only | was recorded as dead; the MP now binds it (chat index.wxml:133 查看当前原单 → `onCardBtn` mode original). Fixed in the 11-28 04:xx re-scan below | fixed (04:xx) |
| pages/userinfo/userinfo share link `?userId=&tab=about` (onShareTimeline / merchant home) | — | `tab` honoured (`SocialPublicProfileView(initialTab:)`, MPReviewedPageScreen.swift:831); missing id → MPUserInfoMissingView with 返回 | OK |
| system chat 举报进度 entry (`openReportMine` → subpackageMember/report-mine, wxml:25) | — | pushed from the chat (IMDriftEntries.swift:49) | OK |

Test: Tests/CoreTests/IMExpandedTests.swift `testSystemCardMiniProgramPagesOpen`. Page host: `IMExpandedNavigationContext.pageDestination` (SessionIMExpandedContext.swift; channel host passes it through, AppSession.swift).

## Sweep rows (18:06 sweep, mp-nav sheets)

| screenshot | finding | change | status |
|---|---|---|---|
| `login-player` (zh-Hans + en) | the 欢迎回来 card drew the logo twice: `images/d_logo.png` is the same mark at a smaller size, not a wordmark | LoginView.swift `brandMark` shows `cy_logo_mark` once | fixed |
| `onboarding-1` en | header and disc read 城瘾 in the English UI | brand copy belongs to en-layout, see For other lanes | n/a here |
| `d2-inbox`, `ia-tabs`, `welcome` | inline 消息 title on the pushed inbox, tab roots with large titles, welcome inline | — | OK |

## Re-scan 11-27 19:xx (sweep build 1300a48db)

| MP page / edge → native | finding | change | status |
|---|---|---|---|
| subpackageB/pages/im/list/index → App/IMInboxViews.swift (`d2-inbox`, sheet-en / sheet-zh-Hans) | names ("Fixture conversation 3" next to 官方) and the preview line wrapped onto two lines; MP wxss:62-73 keeps both on one line with an ellipsis | `.lineLimit(1)` on the name in the standard row; preview `.lineLimit(1)` (3 at AX sizes, where the row already stacks). Sections / order / swipe actions unchanged | fixed |
| City local notification 稍后 / Later action (App/CityKit/CityNotifications.swift) → `MPNotificationTapRouter` | the background 稍后 action (and a custom dismiss) still routed the `page`, so the next foreground jumped to 漫游 although the player chose "later" | `MPNotificationTapRouter.nonOpeningActions` (laterAction + `UNNotificationDismissActionIdentifier`) skip routing; default tap and 开护盾 still land on 漫游 | fixed |
| `login-player` sweep still shows the logo twice | the fix (b9a93003c) is on `mp/r3-nav` but not yet in `ui/combined-r7` (sweep build 1300a48db) | — waits for the integration merge | OK (pending merge) |

## Re-scan 11-27 20:xx (19:15 sweep row, mp-nav zh)

| MP page / edge → native | finding | change | status |
|---|---|---|---|
| pages/login (MP 微信一键登录 is the WeChat runtime's own; app login) → App/LoginView.swift + App/WeChatAppAuthSection.swift (`login-player` zh-Hans) | a disabled 微信登录 row plus 微信登录暂不可用 / 这项功能还没开通 shown to every CN player while the SDK is not wired (dead control, OWNER RULE 2) | `WeChatAppAuthCoordinator.isOffered` (gate open + SDK adapter + exchange service, Core/WeChatAppAuth.swift); the section renders only when offered (or mid-authorization). Apple / 手机号 entries unchanged. UI test `WeChatAppAuthFlowTests` now asserts the row is absent offline | fixed |
| same screen, `这项功能还没开通` / "This isn't switched on yet." row (LoginView.swift:146) | shown only when `session.isConfigured` is false (no API base URL: design fixtures / unconfigured dev builds); a Release build always has a backend, so players never see it | kept as the dev/fixture notice | OK (verified) |
| subpackageB/pages/im/list/index → `d2-inbox` fixture (App/MessagingFixtureSupport.swift, sheet-zh-Hans) | conversation names read "Fixture conversation N" in the Chinese UI (19:50: fixture data follows the UI language) | names are 示例会话 N / Sample conversation N by UI language | fixed |

## Re-scan 11-27 20:3x (sweep build a250afd77, mp-nav sheets)

| MP page / edge → native | finding | change | status |
|---|---|---|---|
| app.json tabBar roots → `ia-tabs` fixture (App/DesignFixtures/IAFixtures.swift, sheet-zh-Hans / sheet-en tile 2) | tab roots showed a centred 首页 / Home plus the debug line "Synthetic fixture" and no large title, so the sweep did not show the real root chrome | each fixture root uses `cyRootHeader(tab)` (large top-left title, OWNER RULE 2) over an empty scroll view with a tertiary tab symbol; debug copy removed | fixed |
| pages/square/list/index landed from a link / notification (`HomeLanding.page` push on 首页) → App/SquareBrowserView.swift | the page owned `NavigationStack(path: [Int])`: pushed onto 首页's `[AppRoute]` stack it nested a second stack (double bar) and `NavigationLink(value: Int)` post rows had no matching destination in the outer path (dead taps) | `embedsNavigationStack` (default true for the 首页 ⋯ 动态 and 消息 sheets); MPReviewedPageScreen passes false. Post rows are view-destination `NavigationLink`s and governance `openPost` sets `navigationDestination(item:)`, so both work in either host. Sections / order unchanged | fixed |
| pages/coop/list/index (link, `.coopList` subscribe tap, club director 联系商家) → CooperationBrowserView | pushed everywhere but `embedsNavigationStack` defaulted to true: nested stack / double bar | both MPReviewedPageScreen and SubscribeMessageTapScreens pass `embedsNavigationStack: false` | fixed |
| pages/addressinfo/addressinfo → ParticipantFormView | the screen wrapped the pushed form in its own `NavigationStack` | `Group` instead; the form's 取消 / 保存 stay | fixed |
| pages/deregister/index and pages/shezhi/shezhi?scene=settings-deregister → AccountComplianceSheet | pushed page showed a `compliance.close` cancellation button next to system back | `showsCloseButton: false` (like pages/shezhi/marketing) | fixed |
| pages/member/index/index, pages/roam/index reaching MPReviewedPageScreen (tab roots) | rendered a second AccountView / RoamBrowserView with its own stack | `MPTabHandoff` → `rootTabSwitch(.mine / .roam)` like pages/index/index (MP switchTab); hosts without the tab switch keep the old screen | fixed |
| subpackageRoam/poi-detail/index → RoamPOIDetailHost → RoamItemDetailView | own `NavigationStack` + 关闭 on the landed push | `embedsNavigationStack` (default true: the map place sheet keeps its stack and 关闭); RoamPOIDetailHost passes false, so the push has system back only | fixed |
| pages/shezhi/shezhi (plain) → SettingsView | own `NavigationStack` + 完成 on the landed push | done in the 22:xx re-scan below | fixed (22:xx) |
| `login-player`, `d2-inbox` tiles | still show 微信登录 / "Fixture conversation N": sweep build a250afd77 predates 81a815048 / 9723767a1 (not yet in `ui/combined-r7`) | — | OK (pending merge) |

## Re-scan 11-27 21:0x (20:55 sweep row, mp-nav en)

| MP page / edge → native | finding | change | status |
|---|---|---|---|
| pages/login → App/LoginView.swift (`login-player` en, sweep bb76e327c) | dead row "This isn't switched on yet." (`auth.notConfigured`, shown when no API base URL) under the sign-in buttons | row removed (P27: a gated channel renders nothing); the phone page itself still reports the unconfigured error when tapped. `region.usLoginPending` kept: it is the US regional notice, not a dead channel (RegionalEntryFlowTests) | fixed |
| same screen, channel order | Sign in with Apple sat above phone sign-in and demoted the phone button to `.bordered` | phone sign-in first and always the one `.borderedProminent` action (no password form); Apple's `SignInWithAppleButton` under it only when `appleConfigurationVerified` (gated → nothing); WeChat row after, only when offered | fixed |
| backend contract 20:40 `/api/compliance/usage-records` (Core/UsageConsentRead.swift:38) → App/SettingsView.swift 设置 list | the only caller is the app-only 同意记录 / usage-evidence row (`UsageConsentReadSettingsEntry`); MP pages/shezhi/shezhi.wxml:14-35 has no such row and the backend does not serve the path, so the page could only show its error | row removed from 设置 (MP list order unchanged); no screen reaches the path any more. Agreement state stays on `/api/compliance/consents/latest` (registration, deregistration, checkout). Core reader + its unit tests left in place (unreachable) so no pin moves; route-capability entry left for debt-r3/coordinator to retire | fixed |
| subpackageA/pages/infomation/infomation (城瘾玩法, landed from a link) → App/MPReviewedPageScreen.swift → SocialPlayGuideView | mode cards 去看看 (MP switchTab 首页 / 漫游) and 去发布广场 / 更多玩法 (switchTab 发布) only cleared the entry and selected the tab: on the 首页 push the page stayed on the stack, and 去看看 → 首页 did nothing visible | both use `leaveForTab` (clear entry, pop the page, select the tab), like the session-share 去漫游 exit; content unchanged | fixed |

## Re-scan 11-27 21:3x (sweep build 405948d58, mp-nav sheets; 首页 menu edges)

Sweep sheets (en / zh-Hans): inbox inline title, ia-tabs large titles, onboarding and welcome OK; `login-player` still shows "This isn't switched on yet." because 405948d58 predates 062af9e5f/b68bb8279 (pending integration merge). Landed-page audit: every MPReviewedPageScreen view with a `NavigationStack` uses it only inside its own sheets, except SettingsView (Open).

| MP page / edge → native | finding | change | status |
|---|---|---|---|
| 首页 更多玩法 → 动态 = MP pages/square/list/index (navigateTo) → App/SessionHomeFeedView.swift | a `.cySheet` with its own stack and 关闭 | `navigationDestination(isPresented: $showsSquare)` push, `embedsNavigationStack: false`, `onClose: nil` (system back), pushed chrome; 登录 still closes it and opens sign-in | fixed |
| 首页 更多玩法 → 浏览模板 = MP pages/template/index (tabBar page, switchTab) | a second copy of the 发布 tab root inside a sheet | selects the 发布 tab (`rootTabSwitch(.publish)`); the sheet stays only as the fallback for hosts without a tab switch (pin test_home_composition unchanged) | fixed |
| 首页 今日票 → MP subpackageMember/signup/index (票夹, navigateTo) | sheet + 关闭 | push of `SessionTicketWalletHost(isPushed: true)` like 我的 → 票夹 | fixed |
| 首页 小游戏 banner (app-only page, `native/mini-games`) → App/SessionHomeFeedView.swift | the only 首页 banner still opening a sheet + 关闭 (activity list / club apply banners push) | `navigationDestination(isPresented: $showsMiniGames)` push, inline title, system back | fixed |
| 我的 合作 row → CooperationBrowserView sheet (App/AccountView.swift:163) | sheet + 关闭 although MP pages/coop/list is a navigateTo page | merchant-gated (`PlayerLaunch.merchantCenterEnabled`, hidden in Release): merchant out of scope | n/a |
| pages/activity/detail → 票夹 (MP navigateTo subpackageMember/signup) → App/ActivityDetailView.swift:312 | `.cySheet` + 关闭 instead of a push | not changed: the footer pill is the zoom source of this sheet (continuity r1, `tileOpenedSheet`) and test_activity_design_structure pins the trigger; see For other lanes | done (B lane: push of SessionTicketWalletHost, test_mp_nav_activity_wallet_push.py) |
| club detail 成员 / 贡献榜 → ClubPublicRosterView member profile sheet (App/ClubPublicRosterView.swift:76) | MP pages/userinfo is a navigateTo page | both hosts pass `profile: nil` (ClubDetailView.swift:291/334), so the sheet is unreachable; no change | n/a |
| 票夹 empty state + 去探索主题 (MP signup/index.js:701 switchTab 首页) in a pushed wallet → App/SessionTicketWalletHost.swift | on 首页 the tab was already selected, so the pushed wallet stayed open (dead tap) | a pushed host pops (`dismiss`) before selecting 首页, like MP switchTab closing the page | fixed |

## Re-scan 11-27 22:xx (sweep build 405948d58 unchanged; Open rows)

| MP page / edge → native | finding | change | status |
|---|---|---|---|
| pages/shezhi/shezhi (plain link, landed as a push on 首页) → App/SettingsView.swift via App/MPReviewedPageScreen.swift | nested `NavigationStack` (double bar) + 完成 next to system back; the 个人资料 card pushed `ProfileSettingsProfileRoute` by value, which the host's typed `[AppRoute]` path cannot push (dead tap) | `SettingsView(isPushed: true)`: no own stack, no 完成, the 个人资料 card is a view-destination link to the new shared `ProfileSettingsProfileSessionDestination` (App/ProfileSettingsProfileRoute.swift); `profileOwner.retire()` only in the sheet form (pushed, onDisappear also fires when a row pushes on top, and the owner leaves with the page). 我的 → 设置 sheet unchanged. MP shezhi list order unchanged | fixed |

## Re-scan 11-27 22:3x (sweep build 8fa84e4d3; mp-nav sheets clean)

Sweep sheets (en / zh-Hans): `login-player` now one mark, phone sign-in only, no gated row ✓; `onboarding-1` reads Chein in en ✓; `d2-inbox` inline 消息 (pushed) ✓; `ia-tabs` large 首页 ✓; `welcome` ✓. No new coordinator row for mp-nav after 20:55. Siri / Shortcuts (`QuestAppIntents.swift`), Control Center (`QuestControlRouteIntent` handler + parked `takePendingRoute`) all route through `MPNotificationTapRouter` → home landing: OK.

| MP page / edge → native | finding | change | status |
|---|---|---|---|
| subpackageB/pages/im/list `onEmptyCta` (收件箱 empty → feed, `wx.switchTab` talent/list + markDiscoverFeed) → App/MessagingHomeView.swift `messaging.list.emptySquare` | opened 动态 as a `.cySheet` with its own stack and 关闭 (popup for a page edge) | `navigationDestination(isPresented: $showsSquare)` push; session host passes `SessionSquareBrowserView(onClose: nil, embedsNavigationStack: false)` + pushed chrome (App/SessionMessagingEntry.swift:33), like 首页 ⋯ 动态. The native 俱乐部 tab has no 全站帖文 feed segment (ClubHomeView A8-03), so 动态 stays the destination. UI test fixture close still pops | fixed |
| pages/square/detail feed-play-card 试玩 (`goPlay` → navigateTo pages/play/index?activityId= / topicId= by `dataType`) → App/SquareDetailView.swift `SquareDetailPlayCard` | native 试玩 opens the related topic detail (play starts from there), one step more than MP; `SquareRelatedTopicDestination` deliberately injects no play/purchase provider | not changed: going straight to `SessionPlayRuntimeView` needs the session play gating in the square host (needs a compiled run); flagged for mp-activity (square owner) / coordinator | done (B lane: 试玩 pushes play, test_mp_nav_square_try_play.py) |

## Re-scan 11-27 23:xx (sweep build 8fa84e4d3 unchanged; carried Open rows)

Merged `origin/ui/combined-r7` (a2baf94fa). Sweep unchanged since 22:3x, so this run takes the carried Open row.

| MP page / edge → native | finding | change | status |
|---|---|---|---|
| pages/member/index → 设置 (MP profile index.wxml:17 icon_set, navigateTo pages/shezhi/shezhi) → App/AccountView.swift | `.large` sheet with its own stack + 完成 (popup for a page edge, OWNER RULE 2) | `navigationDestination(isPresented: $showsSettings)` push of `SettingsView(…, isPushed: true)` + `.cyPushedChrome()`: no own stack, no 完成, system back; the 城瘾玩法 guide hand-off (`SettingsGuideHandoff`) now finishes on the pop (`onChange(of: showsSettings)` false) instead of the sheet's onDismiss, same begin/request/finish order; Settings no longer marks the 我的 root "sheet open" for replayed links (a push does not cover the tabs). MP shezhi list order unchanged | fixed |
| signed-out 我的 root ⋯ → 设置 (App/WelcomeView.swift:66) | still a sheet (shared `cySheet(item:)` with 登录 / legal) | not changed this run: the welcome page is also the launch screen without a host stack; flagged | done (B lane verified: already a push, WelcomeView.swift:67-68) |

## Re-scan 11-27 23:3x (sweep build b3b03703a; mp-nav sheets clean)

Sweep sheets (en / zh-Hans): `d2-inbox` inline 消息 ✓, `ia-tabs` large 首页 ✓, `login-player` one mark + phone sign-in only ✓, `onboarding-1` reads Chein in en ✓, `welcome` ✓. No coordinator row for mp-nav after 20:55; this run takes the carried Open row.

| MP edge → native view | before | after | status |
|---|---|---|---|
| signed-out 我的 root / launch welcome ⋯ → 设置 (MP navigateTo pages/shezhi/shezhi) → App/WelcomeView.swift | `.cySheet(item:)` case `.settings` with its own stack + 完成 | both welcome modes already own a `NavigationStack` (the 23:xx note was wrong): `navigationDestination(isPresented: $showsSettings)` push of `SettingsView(isPushed: true)` + `.cyPushedChrome()`, system back, like 我的 → 设置; consent re-read on the pop. 登录 / legal stay sheets (MP popups). UI tests EntryFlowTests / NativeSettingsReuseFlowTests leave Settings with the nav-bar back button instead of 完成/Done | fixed |

## Re-scan 11-28 00:xx (sweep build 793c3190b; mp-nav sheets clean)

Merged `origin/ui/combined-r7` (793c3190b). Sweep sheets (en / zh-Hans): `d2-inbox` inline 消息 ✓, `ia-tabs` large 首页 / Home ✓, `login-player` one mark + phone sign-in only ✓, `onboarding-1` Chein in en ✓, `welcome` ✓. No new coordinator row for mp-nav. Next pages without a row: 发布 shelf (pages/templatedetail/shelf openTopic / openGame → topic-preview / templatedetail: `navigationDestination` / `NavigationLink` pushes, OK) and 俱乐部 帖文 feed edges (MP talent/list index.js:229-281).

| MP edge → native view | before | after | status |
|---|---|---|---|
| pages/talent/list 帖文 (and club detail 帖子) 引用卡 → pages/topic/index/index (`onPostReference`, index.js:241-246 navigateTo) → App/ClubPostReferenceView.swift | `.cySheet(item:)` `.large` with its own `NavigationStack` + 关闭 (popup for a page edge, OWNER RULE 2) | `NavigationLink` push of `ClubPostReferenceDestination` (no own stack, no 关闭, `.cyPushedChrome()`, system back); the destination still re-checks the route and pops when the post / identity / scope changed. Row content and MP order unchanged | fixed |
| pages/talent/list 帖文 引用卡 现在去玩 → pages/play/index?topicId= (`onPostReferencePlay`, index.js:248-252 navigateTo) → App/ClubPostPlayPreview.swift | `.cySheet(item:)` `.large` with its own `NavigationStack` + 关闭 around `SessionPlayRuntimeView` | `NavigationLink` push of `ClubPostPlayDestination` (no own stack, no 关闭, `.cyPushedChrome()`), same as topic 开始 (`showingPlay` push); route / identity / revision re-checks still pop it; signed-out 登录 stays a sheet (MP popup) | fixed |
| pages/club/detail 成员 / 贡献榜 row → pages/userinfo/userinfo (`goMemberProfile`, detail index.js:2506 navigateTo) → App/ClubPublicRosterView.swift | `.cySheet(item:)` `.large` with its own `NavigationStack` | `navigationDestination(item:)` push of `SocialPublicProfileView` + `.cyPushedChrome()`; the roster's onDisappear reset is skipped while the profile is pushed (as with the sheet), scene-phase / identity checks still close it | fixed |
| talent/list 帖文 post tap / author / club chip → square detail, club detail (postId), pages/userinfo (onPostTap / onPostUser / onPostClub) | — | `navigationDestination(item:)` pushes in ClubCommunityFeedView (ClubCommunityViews.swift:471-493) | OK |

## Re-scan 11-28 00:4x (sweep build 283dd3b52; mp-nav sheets clean)

Merged `origin/ui/combined-r7` (283dd3b52). Sweep sheets (en / zh-Hans) `d2-inbox`, `ia-tabs`, `login-player`, `onboarding-1`, `welcome`: clean, no new coordinator row for mp-nav. Contract-cleanup row `/api/compliance/usage-records` already fixed (21:0x). Next edge without a row: club detail 帖子 post-card author.

| MP edge → native view | before | after | status |
|---|---|---|---|
| pages/club/detail 帖子 post-card author → pages/userinfo/userinfo (`onPostUser`, detail index.js:2895-2897 navigateTo) → App/ClubPostAuthorProfile.swift | `.cySheet(item:)` `.large` with its own `NavigationStack` + 关闭 around `SocialPublicProfileView` | `NavigationLink` push of `ClubPostAuthorDestination` (no own stack, no 关闭, `.cyPushedChrome()`, system back); destination still re-checks post / identity / profile reader and pops when stale. Author label (avatar + name) unchanged; `club.postAuthor.close` retired | fixed |

## Re-scan 11-28 hourly (merged combined-r7 f8574edab; backend field audit row 00:30)

Merged `origin/ui/combined-r7` (f8574edab), clean. Took the brief's app-side row **[mp-nav] chat-info "mark read"**.

| MP edge → native view | before | after | status |
|---|---|---|---|
| subpackageB/pages/im/chat markRead (index.js:862-866: `POST /api/im/read` `{conversation_id, read_to}`) → chat info 标为已读 (App/IMExpandedViews.swift:370-374) → `IMExpandedService.perform(.readCursor)` (Core/IMExpandedService.swift) | sent `last_message_id` + `ack-<uuid>` request id; server reads only `read_to`, marked the whole chat read, and the app then failed decoding the reply as a channel ACK (`malformedResponse`) | sends `read_to` + a lowercase UUID `request_id` (validated through `OrdinaryIMReadRequest`); decodes `OrdinaryIMReadReceiptWire` (source / conversation / request id / requested_read_to must match; `APPLIED` → read, `PENDING`/`NOT_FOUND` → unknown outcome, retry keeps the same request). Unit test `IMExpandedTests.testChannelReadSendsCursorAndKeepsTheSameRequest` rewritten for the MP wire shape (read_to present, no last_message_id, mismatched cursor rejected, `ack-` / uppercase ids rejected before any request). Not compiled here | fixed |
| pages/square/detail 作者头像 → 查看主页 (`goUserInfo`, index.js:160-165 navigateTo pages/userinfo) and comment author → App/SquareDetailView.swift:215-219, :474 | pushed `SocialPublicProfileView` without the shared pushed chrome, so the tab bar came back on the profile and the page ground/tint were the pushing stack's (the `cloudProfile` push at :199-203 already had it) | `.cyPushedChrome(domain: .player)` on both pushes, same as every other L2 profile push. MP order / content unchanged | fixed |

## Re-scan 11-28 01:xx (merged combined-r7 907570051; sweep 01:20 has no mp-nav row)

Merged `origin/ui/combined-r7` (907570051). No coordinator row for mp-nav after 00:20. Next edges without a row: in-page profile / page pushes that skipped the shared pushed chrome (same defect as the square-detail author fix: a push without `.cyPushedChrome()` above a pushed page brings the tab bar back and uses the pushing stack's ground/tint).

| MP edge → native view | before | after | status |
|---|---|---|---|
| pages/activity/detail 报名的人 → pages/userinfo/userinfo (navigateTo) → App/ActivityDetailView.swift `profileSelection` | pushed `SocialPublicProfileView` without pushed chrome | `.cyPushedChrome(domain: .player)` | fixed |
| pages/activity/detail 我的订单 → subpackageMember order list (navigateTo) → `showsOwnOrders` push | no pushed chrome | `.cyPushedChrome(domain: .player)` (play runtime push unchanged: it owns its own chrome) | fixed |
| pages/club/detail 成员 / 贡献榜 / leaderboard member → pages/userinfo or CRM customer (`goMemberProfile`, navigateTo) → ClubMembersView.swift, ClubDetailR8Mounts.swift (×2), ClubGovernanceViews.swift leaderboard | no pushed chrome on the destination | `.cyPushedChrome()` (domain inherited from the club page) | fixed |
| club enrollment registrant → pages/userinfo / check-in (navigateTo) → ClubEnrollmentView.swift destination owner | no pushed chrome | `.cyPushedChrome()` on the destination | fixed |
| pages/square/list author → pages/userinfo (navigateTo) → SquareBrowserView.swift `profileMember` | no pushed chrome | `.cyPushedChrome(domain: .player)` | fixed |
| 我的 关注 / 粉丝 list row → pages/userinfo (navigateTo) → ProfileFollowListView.swift | no pushed chrome | `.cyPushedChrome()` | fixed |
| 邀请记录 member → pages/userinfo → SocialInviteHistoryView.swift | no pushed chrome | `.cyPushedChrome(domain: .player)` | fixed |
| 好友 directory → profile / 备注 / 删除 / chat child pushes → NativeFriendDirectoryView.swift | no pushed chrome on any child | one `.cyPushedChrome()` around the child switch | fixed |

Sections / order / content unchanged on every page; navigation only. Not compiled here.

## Re-scan 11-28 02:xx (merged combined-r7 a32387e9b; sweep 01:50 has no mp-nav row → "Next round" list)

Sweep sheets (en / zh-Hans) `d2-inbox`, `ia-tabs`, `login-player`, `onboarding-1`, `welcome`: clean. No open coordinator row for mp-nav, so this run takes "Next round" item 1/2 on the sign-in page (P27). The MP has no login page (WeChat popup), so the native first screen keeps its current sections in order: mark + title → consent (when declined) → phone sign-in → Apple (when approved) → WeChat (when offered) → legal footer.

| page → native view | principle | change | fixture (before → after) | status |
|---|---|---|---|---|
| sign-in sheet → App/LoginView.swift | P27 left-aligned title, one brand mark | header was a centred 88 pt mark + centred title/subtitle; now one 56 pt mark and title/subtitle leading-aligned (`VStack(alignment: .leading)`), Dynamic Type `.title` / `.subheadline` unchanged | `login-player` centred card → leading header | fixed (not compiled here) |

Gates: scaffold ok, a11y 0 new, ratchet 46 / baseline 46 / new 0, design consistency PASS, missing string keys 0, en strings blocking 0.
| same | motion / feedback | `.sensoryFeedback(.success)` when `session.account?.id` goes nil → non-nil (sign-in completes, just before the sheet dismisses); no animation added, so nothing for Reduce Motion | — | fixed |

## Re-scan 11-28 03:xx (merged combined-r7 41374363f; sweep 02:20 "mp-nav clean" → Next round item 2, motion/feedback)

| page → native view | principle | change | fixture | status |
|---|---|---|---|---|
| 消息 收件箱 / 发件箱 tab row (MP subpackageB/pages/im/list index.wxml:11) → App/MessagingHomeView.swift scope Picker | feedback | `.sensoryFeedback(.selection, trigger: box)` on the segmented control; sections/order unchanged; states already covered by `MessagingReadScreen` (ProgressView loading, MessagingIssueView error / signed-out / unconfigured + retry, `.refreshable`, ContentUnavailableView empty with MP copy) | `d2-inbox`, `d2-inbox-empty` | fixed (not compiled here) |

Gates: scaffold ok, a11y 0 new, ratchet 46 / baseline 46 / new 0, design consistency PASS, missing string keys 0, en strings blocking 0.
| launch welcome consent checkbox (MP pages/privacy/index.wxml:10) → App/WelcomeView.swift `consentRow` | feedback | `.sensoryFeedback(.selection)` on a tap counter (`consentTaps`), so only the player's own check / uncheck ticks, not the stored agreement syncing in on appear / scene change | `welcome` | fixed (not compiled here) |

Gates: scaffold ok, a11y 0 new, ratchet 46 / baseline 46 / new 0, design consistency PASS, missing string keys 0, en strings blocking 0.
| sign-in sheet → App/LoginView.swift | feedback | `.sensoryFeedback(.warning)` when `session.errorKey` becomes non-nil (failed code / sign-in), next to the existing success tick | `login-player` | fixed (not compiled here) |

Gates: scaffold ok, a11y 0 new, ratchet 46 / baseline 46 / new 0, design consistency PASS, missing string keys 0, en strings blocking 0.

## Re-scan 11-28 03:xx (b) (merged combined-r7 ad55acd94; Next round item 3, all states)

Backend audit row **[mp-nav] chat-info mark read** (round 4, 00:30): already in the branch — `IMMutation.readCursor` posts `conversation_id` + `read_to` + a lowercase UUID `request_id` and decodes `OrdinaryIMReadReceiptWire` (Core/IMExpandedService.swift:60-64, 91-95; App/IMExpandedViews.swift:370-374). Verified, no change.

| page → native view | state | change | fixture | status |
|---|---|---|---|---|
| 消息 inbox (MP subpackageB/pages/im/list cy-error) → App/MessagingHomeView.swift via `MessagingReadScreen` | error: 加载失败 + server line + 重试 | new design fixture; the fixture server line follows the UI language (was English "Synthetic service failure" in zh) | `d2-inbox-error` (new) | fixed (not compiled here) |

Gates: scaffold ok, a11y 0 new, ratchet 46 / baseline 46 / new 0, design consistency PASS, missing string keys 0, en strings blocking 0.
| same (MP cy-empty no-permission 登录后查看消息) | signed out | new design fixture (lock icon, sign-in hint; 登录 button when the root sign-in is available) | `d2-inbox-signed-out` (new) | fixed (not compiled here) |

Gates: scaffold ok, a11y 0 new, ratchet 46 / baseline 46 / new 0, design consistency PASS, missing string keys 0, en strings blocking 0.
| same (MP first load) | loading | new design fixture (`ProgressView` 正在加载…, 15 s fixture delay) | `d2-inbox-loading` (new) | fixed (not compiled here) |

Gates: scaffold ok, a11y 0 new, ratchet 46 / baseline 46 / new 0, design consistency PASS, missing string keys 0, en strings blocking 0.
| same | empty | already `d2-inbox-empty` (ContentUnavailableView, MP copy, one action) | — | OK |

Coordinator: please add `d2-inbox-error`, `d2-inbox-signed-out`, `d2-inbox-loading` to the mp-nav sweep list.

## Re-scan 11-28 04:xx (combined-r7 ad55acd94 already merged; sweep 03:04 mp-nav sheets clean)

No open coordinator row for mp-nav. Notification / subscribe-message landings re-checked (City + play reminder carry `page`; subscribe pages land through `MPParityDestination` with pushed chrome): OK. Next edge without a correct row: IM review-result card.

| MP edge → native view | before | after | status |
|---|---|---|---|
| subpackageB/pages/im/chat review-result card 查看当前原单 (index.wxml:133 → `onCardBtn` mode original → `_openCardOriginal` → `originalUrl`, system-card-target.js:15-25: `result.bizType` COMMUNITY_POST → pages/square/detail, TOPIC → pages/topic/index/index, `?id=<bizId>`, card `action` must match) → App chat bubble + message detail via `IMCardAction` | only 查看处理结果 (the generation-time record sheet); no way to the reviewed post / topic | `IMSystemCardTarget.reviewOriginal` (Core/IMChatCardReport.swift) + a second action `im.full.currentOriginal` 查看当前原单 / "View the current original" (Core/IMExpandedContracts.swift) → existing `.squarePost` / `.topic` pushes in MessagingHistoryView `answerCard` and MessagingMessageDetailView. System sender only; other bizTypes and a mismatched `action` add nothing. Unit test `IMExpandedTests.testReviewResultCardOpensCurrentOriginal`. Not compiled here | fixed |

## Route coverage

All 136 non-merchant MP pages in `app.json` resolve natively (MPReviewedPageScreen cases or `MPParityDestination`), except four pages that are parsed (`Core/MiniProgramPageLink.swift`) but have no native screen case: `pages/playkit/index/index`, `pages/publishkit/index/index` (MP kit galleries), `pages/crop/index` (MP image-crop utility) and `subpackageP3/pages/badge-3d/index` (MP 3D badge viewer). No native player control links to them; left for the coordinator to confirm they stay unrouted.

## Pins updated

- Tests/ContractChecks/test_account_collection_structure.py:113 — splits AccountView at `.navigationDestination(isPresented:$showsSettings)` (设置 is a push, not `.cySheet`).

- Tests/ContractChecks/test_i03_notification_blacklist_closeout.py:53 — expects the guarded `if !isPushed { profileOwner.retire() }` (sheet still retires; a pushed Settings leaves the owner with the popped page).
- Tests/ContractChecks/test_ticket_wallet_play_entry.py:19 — looks for the wallet `navigationDestination` line instead of the old `.cySheet` (wallet is now a push).

## Coordinator sweep rows (16:37 / 16:53)

| row | finding | status |
|---|---|---|
| `d2-city` "City tab root has no large top-left title, only a refresh button" | CityPlayerView is not a tab root: it is pushed from 漫游 ⋯ 更多 → 城市 (RoamBrowserView.swift:282 with `.cyPushedChrome()`) and from the 城市大富翁 ⋯ menu (RoamTerritoryView.swift:39). Per OWNER RULE 2 a pushed page keeps its inline title (`city.read.title`, CityPlayerView.swift:177-178); the d2-city fixture hosts it in a bare NavigationStack, so the screenshot shows no back button. The five tab roots all carry the large title (P1, P2, P7 above). Hero text on the gradient is ds-consistency's half | n/a (verified, no change) |

## Open (carried)

- 我的 → 设置 and signed-out Welcome ⋯ 设置 are both pushes now (23:xx / 23:3x).
- 漫游护照与工具 hub sheet (owner Q9) and topic 编辑 editor sheet — kept, see the edge table.

## For other lanes

- mp-home / motion: activity detail → 票夹 (ActivityDetailView.swift:312) is still a sheet with 关闭; MP navigateTo = push (OWNER RULE 2). The footer-pill zoom can stay on a push (`navigationTransition(.zoom)`), so the owner of continuity r1 should convert it.

- mp-states / coordinator: the 消息 inbox preview is always "打开会话查看消息" (`MessagingPreview`, App/MessagingComponents.swift:300; `MessagingConversation` drops `lastMsgText` because recalled text may survive in it). MP `fmtPreview` shows the last message text / [图片] / [系统卡片]. Showing it needs a recall-safe server field first; left as is (privacy decision).

- en-layout: `onboarding-1` (en) header and centre disc show 城瘾; LoginView `brandMark` and SettingsAboutView `appName` use `Text(verbatim: "城瘾")` (en should read Chein).

## Re-scan 11-28 05:xx (merged combined-r7 733bfb368; sweep 03:49 mp-nav sheets clean, no coordinator row)

Next edge without a row: sign-in from club pages landed by a share card / link (MP `pages/club/detail/index?id=&postId=` share path, club/detail index.js:3502; talent/list index.js:590).

| MP edge → native view | before | after | status |
|---|---|---|---|
| landed `pages/club/detail/index` (share card, link, notification) → 申请加入 / members / activity sign-in prompts → App/MPReviewedPageScreen.swift:891 `ClubDetailView` | `onSignIn: {}`: the signed-out 登录 action did nothing (same dead-button defect fixed for Square at 18:10) | `onSignIn: { signIn() }` = clear entry + 我的 tab sign-in, like every other landed page | fixed (not compiled here) |

Gates: scaffold ok, a11y 0 new, ratchet 46 / baseline 46 / new 0, design consistency PASS, missing string keys 0, en strings blocking 0.
| landed `pages/talent/list/index` → App/MPReviewedPageScreen.swift:87 `ClubHomeView`; owned-club fallback (`ownedClubs`, :909 `ClubOwnedView`) | same `onSignIn: {}` | same `{ signIn() }` | fixed (not compiled here) |

Gates: scaffold ok, a11y 0 new, ratchet 46 / baseline 46 / new 0, design consistency PASS, missing string keys 0, en strings blocking 0.

Sections / order unchanged; navigation only.

## OWNER REQUIREMENT 11-28 04:30 — sign-in methods (merged combined-r7 at 06:xx)

| item | native file | before | after | status |
|---|---|---|---|---|
| 1. P27 order + US market | App/LoginView.swift `loginForm`, App/AuthChannelView.swift `PhoneSignInForm` | first screen: 手机号登录 (US: "More ways to sign in"), then Apple, then WeChat; US showed `region.usLoginPending` on both the first screen and the phone page (no phone field) | phone first in both markets (`auth.channels.phoneTitle`), then WeChat (CN, SDK-gated), then Sign in with Apple (both markets, gated by `appleConfigurationVerified`). `region.usLoginPending` removed from both views; the phone page is shown for any configured market (`AppSession.supportsPhoneSignInInput`, in LoginView.swift so AppSession does not grow). Country menu already defaults from the market (`PhoneCountryCode.launchDefault`) | fixed (not compiled here) |

Gates: scaffold ok, a11y 0 new, ratchet 46 / baseline 46 / new 0, design consistency PASS, missing string keys 0, en strings blocking 0.
| 4. +1 formatting | App/AuthChannelView.swift `onChange(of: phone)` → `PhoneCountryCode.fieldText` | already groups `(555) 123-4567`; E.164 wire via `AuthChannelInput.phone` | verified, no change | n/a |
| 2. Alipay adapter | Core/AlipayAppAuth.swift (`AlipayAppAuthGate`, `AlipaySDKConfiguration`, `AlipaySDKAuthDriving`, `AlipayAuthAdapter`, `AlipayAppAuthService`, `AlipayAppAuthCoordinator`); App/AlipayAppAuthSection.swift; LoginView third-party row after WeChat | not present | backend-signed `authInfo` (`GET api/login/alipay/auth-info`) → SDK driver behind a protocol (`<scheme>://safepay` URL callback, `resultStatus` 9000 + `result_code=200` → `auth_code`, 6001 = cancelled) → `POST api/login/alipay` `auth_code` → `/api/userInfo` id check → shared `commitChannelLogin`. Gate defaults off and no driver/service is wired (no SDK binary), so the row renders nothing (P27). zh/en `auth.alipay.*` strings. Unit test Tests/CoreTests/AlipayAppAuthTests.swift (stub driver + stub transport: gated default, result parsing, callback scheme, full sign-in, cancel). Not compiled here. Remaining wiring (owner Alipay app + SDK): driver, `AlipaySDKConfiguration(appScheme:)`, gate, and `onOpenURL` → `adapter.acceptsURL` | fixed (gated) |
| 2b. Alipay wiring | App/AppSession.swift | — | dropped: owner correction 11-28 04:45 (no Alipay login) | dropped (11-28 07:xx) |
| 3. MP-account sync note | WeChat login result | not present | needs the backend to say the account came from the mini-program (no such field in `api/login/wechat/app` today); next run checks the backend receipt for the field name | done (B lane: closed app-side by Cursor K40 `0c3aaee3e`, `linkedMiniProgram` note; see B receipt) |

Pins: Tests/ContractChecks/test_pkg19_login_deletion_chain.py:58-59 (phone page follows any configured market, owner 04:30); Tests/AppUITests/RegionalEntryFlowTests.swift US cases now expect the +1 phone field instead of the pending row. Note: a US *build* still has no approved host (`ReviewedMarketLaunch.approvedBaseURLs`), so there the phone page shows the existing `auth.notConfigured` line until a host is approved (coordinator/backend).

Pins (Alipay commit): Tests/ContractChecks/test_remaining_native_clients.py:46 splits at `func commitChannelLogin(` (now internal so the Alipay channel shares the WeChat commit; `weChatContext` also internal).
Pins (07:xx): Tests/ContractChecks/test_wechat_app_auth.py:38 — LoginView host now reads `channelCoordinator` (returns `session.authChannels`; DEBUG fixture may inject an Apple-approved coordinator).

## Re-scan 11-28 06:xx — US phone gating (after the parallel 04:30 commits above)

A parallel run of this lane showed the US phone page for any configured market (`supportsPhoneSignInInput`), but the US had no `AuthChannelService` (built for the CN capability only), so the page ended on the dead `auth.notConfigured` row (20:55 sweep finding, P27). Order phone → WeChat → Alipay → Apple kept; Alipay adapter = the one above (my duplicate dropped).

| item | before | after | status |
|---|---|---|---|
| 1b. US +1 phone, gated | US phone page always shown, no service behind it | `RegionalConfiguration.implementedCapabilities` US = `[.internationalPhone]` + `canUseInternationalPhone` / `canUsePhoneSignIn`; `authChannelService` built for `canUsePhoneSignIn` (App/AppSession.swift); `AppSession.supportsPhoneSignIn` (App/AppSession+PhoneSignIn.swift) = CN, or US once the deployment verifies `.internationalPhone`; LoginView `phoneEntrySection` renders the phone row only then; AuthChannelView keeps only a status footer when phone is hidden. Unit test `RegionalConfigurationTests.testUSPhoneNeedsVerificationAndBackend` | fixed (not compiled here) |

Gates: scaffold ok, a11y 0 new, ratchet 46 / baseline 46 / new 0, design consistency PASS, missing string keys 0, en strings blocking 0.

Pins: test_pkg19_login_deletion_chain (`canUsePhoneSignIn` / `supportsPhoneSignIn`), test_regional_storage_boundaries, test_cn_native_login_contract (US implements `.internationalPhone`), RegionalConfigurationTests + USAppleServiceTests (US all-verified set = `[.internationalPhone]`), RegionalEntryFlowTests (UI-test deployment verifies nothing → US sheet shows no pending notice and no phone row).

## Re-scan 11-28 07:xx — OWNER CORRECTION 04:45 + sweep 04:50 (merged combined-r7 at ab0e4727d)

| item | native file | before | after | status |
|---|---|---|---|---|
| Drop Alipay login (owner 04:45: Alipay is payment only) | Core/AlipayAppAuth.swift, App/AlipayAppAuthSection.swift, Tests/CoreTests/AlipayAppAuthTests.swift, App/LoginView.swift; `auth.alipay.*` strings | gated Alipay row after WeChat | files and strings removed; Alipay *payment* belongs to mp-activity | fixed |
| `login-player` (EN, sweep 13a6690eb) shows only "Phone sign-in" | App/LoginView.swift `loginForm` | order phone → WeChat → Apple; fixture used a bare `AppSession()` with no reviewed composition, so `appleSignInApproved` was false and Apple's button never rendered | order Sign in with Apple → WeChat (CN) → phone (+86 / +1 picker on the phone page). Release CN with production gates already approves Apple (`AppCompositionRoot.appleSignInApproved`); the `login-player` fixture now passes an Apple-approved `AuthChannelCoordinator` through `LoginView.DesignOverride.authChannels` (App/DesignFixtures/OnboardingFixtures.swift) so the sweep shows the shipped channel set | fixed (not compiled here) |

Gates: scaffold ok, a11y 0 new, ratchet 46 / baseline 46 / new 0, design consistency PASS, missing string keys 0, en strings blocking 0.
| WeChat "shown only when WeChat is installed" | Core/WeChatAppAuth.swift (`WeChatAppAuthorizing.isAppAvailable`, default true), Core/WeChatSDKAuthAdapter.swift (`driver.isInstalledAndSupported`) | `isOffered` = gate + adapter + service: a CN phone without WeChat saw a button that ended in `.unavailable` | `isOffered` also needs `adapter.isAppAvailable`. Unit test `WeChatSDKAuthAdapterTests.testWeChatOfferedOnlyWhenInstalled` | fixed |
| Equal-width 50 pt buttons | App/WeChatAppAuthSection.swift | WeChat was a plain inset list row with the status rows inside the same card | full-width `.bordered` `.controlSize(.large)` button on a clear row (same width/height as Apple's 50 pt `SignInWithAppleButton` and the `.borderedProminent` phone button); working / cancel / error moved to the section footer; the static "not configured" row is gone (button disabled instead, P27) | fixed (not compiled here) |

Gates: scaffold ok, a11y 0 new, ratchet 46 / baseline 46 / new 0, design consistency PASS, missing string keys 0, en strings blocking 0.

Still open: 3. MP-account sync note (backend field) — blocked. US Apple sign-in waits for a reviewed US host (`appleSignInApproved` is CN-only while the US build has no approved base URL).

## Re-scan 11-28 08:xx — universal-link paths for MP share cards (merged combined-r7 7a7d2708a)

Merged `origin/ui/combined-r7` (xcstrings: theirs, no mp-nav-only keys). Sweep a4142df0d mp-nav sheets (en / zh-Hans): inbox, ia-tabs, login-player, onboarding-1, welcome read correctly; login-player still shows phone only because that build predates the 07:xx Apple-fixture fix. No new coordinator row for mp-nav; item 3 (MP-account sync note) still blocked on the backend field.

Next edge without a row: MP share paths (`onShareAppMessage` / `onShareTimeline` `path:`) vs `docs/release/aasa.json`. Every MP page already parses (`NativeNavigationContract.parse` → `MiniProgramPageLink`), but the AASA only claimed some of them, so a web link to the others would open Safari instead of the app once the domain is approved.

| MP share path (source) → native | before | after | status |
|---|---|---|---|
| `/pages/activity/list/index` (activity/list index.js:365) | not in AASA | added | fixed |
| `/pages/userinfo/userinfo?userId=&tab=` (cy/profile index.js:2429) | not in AASA | added | fixed |
| `/pages/templatedetail/topic-detail/index?id=` (topic-detail index.js:317) | not in AASA | added | fixed |
| `/subpackageRoam/official-route/index?id=` (official-route index.js:9 SHARE_PATH) | not in AASA | added | fixed |
| `/subpackageA/pages/infomationdetail/infomationdetail?id=` (infomationdetail.js:161) | not in AASA | added | fixed |
| `/pages/index/index`, `/pages/roam/index`, `/pages/talent/list/index` (tab roots as default share) | not in AASA | left out: a web link to a tab root is the site home, not an app page | n/a |

For coordinator/owner: universal links route nothing yet — `AppSession.nativeEntryLinkPolicy` is built with `verifiedHTTPSOrigins: []` (App/AppSession.swift:7092) until the associated domain is approved and the AASA is hosted. No code change here.

## Re-scan 11-28 09:xx — MP invite card links (merged combined-r7 at 94bd848c4)

Merged `origin/ui/combined-r7` (xcstrings: theirs + our extra keys). Sweep still build 7a7d2708a (already checked at 08:xx; mp-nav sheets read correctly). No new coordinator row for mp-nav; item 3 (MP-account sync note) still blocked on the backend field. Next edge without a row: the MP invite share card.

| MP edge → native | before | after | status |
|---|---|---|---|
| MP invite card `/pages/index/index?inviter=<uid>` (cy/profile index.js:2413, myinvite.js:25; older cards `?id=`; home QR `?scene=`) → MP home onLoad keeps the inviter, binds `POST /api/user/setInviter` after sign-in (index.js:37, 318, retryPendingInviter) | `pages/index/index` takes no query, so the link / notification `page` / `chein://mp/pages/index/index?inviter=` became a route error sheet and the inviter was lost | `NativeNavigationContract.homeReferral` (Core/NativeNavigationCompletion.swift): same keys as `/door` (`scene`, `inviter`, `id`, numeric inviter) → `.door(DoorIntent)`; `chein://mp` uses the same reader (App/MPParityDeepLinkEntry.swift). `receiveNativeIntent(.door)` queues the inviter (existing `DoorReferralQueue`, binding stays behind its own switch); an inviter-only link lands on the 首页 tab (`HomeLanding` `.door` without scene → `.tab(.home)`) instead of an extra sheet, like MP; a door scene keeps the door sheet (scan → topic / play / home). Unit test `DoorReferralTests.testMiniProgramHomeInviteCardIsDoorIntent`. Not compiled here | fixed |

## Re-scan 11-28 10:xx — function-audit share rows (merged combined-r7 at d2ddb1a9b)

Merged `origin/ui/combined-r7` (xcstrings: theirs; our 14 orphan `auth.alipay.*` keys dropped, no code reads them since 07:xx). Sweep still build 7a7d2708a (checked 08:xx). No new coordinator row for mp-nav; P1-1 (URL types / associated domains / verified origins) belongs to the `fix/1128-wechat-login` worker, not this lane; item 3 (MP-account sync note) still blocked on the backend field. Next row in my area: function audit `1128-functions.md:129` "Topic-template deck 分享主题模板 → Broken".

| MP edge → native | before | after | status |
|---|---|---|---|
| pages/templatedetail/topic-detail/index `onShareAppMessage` (index.js:317 `path: /pages/templatedetail/topic-detail/index?id=`) → App/DiscoveryTemplateDetailView.swift `topicShareOffer` → `PublicContentShareLink.topicTemplate` | `topicTemplate(id:)` accepted only `.content` intents, but the parser types this MP page as `.miniProgramPage` (PC-A-8-1), so it was always nil and the ShareLink shared the bare text `/pages/templatedetail/topic-detail/index?id=N` | uses the shared `reviewedPage` check (same as club / club-ticket shares): the https link that parses back to the same MP page; the path text stays only as the fallback for a non-canonical id. Same link shape as the topic and template shares; it opens the app once the P1-1 domain lands (AASA already claims the path, 08:xx) | fixed (not compiled here) |

Gates: scaffold ok, a11y 0 new, ratchet 46 / baseline 46 / new 0, design consistency PASS, missing string keys 0, en strings blocking 0.
| subpackageA/pages/infomationdetail share (infomationdetail.js:161) → App/SocialGuideViews.swift `informationShare` → `PublicContentShareLink.information` | same defect: always nil, shared the path text | same `reviewedPage` fix | fixed (not compiled here) |

Gates: scaffold ok, a11y 0 new, ratchet 46 / baseline 46 / new 0, design consistency PASS, missing string keys 0, en strings blocking 0.

Tests: Tests/CoreTests/PublicContentShareLinkTests.swift `testTopicTemplateSharesTheParsedUniversalLink` (replaces the old "not parsed, copy only" pin) and `testInformationSharesTheParsedUniversalLink`. Level C/B unchanged (navigation only; no section/order change).

## Re-scan 11-28 10:3x — remaining mp-nav audit rows (twin run took the share rows above)

| audit row | MP → native | finding | status |
|---|---|---|---|
| 1128-functions row 288 (IM inbox → 举报结果, "Not traced") | MP has no inbox-level report row: report progress lives only in the 城瘾小助手 system chat ("系统消息只放在城瘾小助手 … 不再在消息列表单列", im/chat index.js:192) → 我的举报 (`/subpackageMember/report-mine/index`) | MP entry is present: `MessagingHistoryView.swift:188` renders `IMReportProgressEntry` for the system notice with the unread count (`CloudB3Production.swift:230`, `GET api/v1/community/notifications`) → `SquareReportProgressView` (`SessionMessagingEntry.swift:40`). The inbox ⋯ 举报结果 row (`SessionMessagingEntry.swift:50`) is a different, app-only screen: the local journal of channel reports whose outcome was unknown, read back with `GET api/channel-platform/governance/reports/requests/{uuid}` (`Core/NativeChannelReportFlow.swift:166`), granted `.liveInProduction` (`Core/ChinaReviewedRouteCapability.swift:932`); unavailable / read-failed / empty states present. Closed loop; kept because removing it would strand pending reports | verified, no change |
| row 293 (IM 发送图片 Release-off) | — | audit P1-28, owned by `fix/1128-publish` / mp-publish | n/a (other lane) |
| rows 130, 131, 397 (chein:// URL types, universal links, WeChat SDK callback) | — | P1-1 / P0-5, owned by `fix/1128-wechat-login` | n/a (fix worker) |

| MP edge → native | before | after | status |
|---|---|---|---|
| `subpackageB/pages/im/list` empty state CTA 去发现找人 (index.wxml:103-108; index.js:345-349 `onEmptyCta` → `switchTab('/pages/talent/list/index')` with `markDiscoverFeed`, 2026-10-29 "去发现页的全站帖文找人") → App/SessionMessagingEntry.swift `SessionMessagingHome.openDiscoverFeed`, App/MessagingHomeView.swift `emptyFeedAction` | copy already MP (`im.inbox.emptySquare` = 去发现找人 / Find people in Discover), but the button pushed the Square browser on top of the inbox — a different page, and a second feed stack | pops the inbox (`dismiss`) and hands `pages/talent/list/index?tab=feed` to `receiveNativeIntent`, the same path as the 帖文 share card: 俱乐部 tab, 帖文 top tab. Same visibility guards (loaded, genuinely empty direct list, no search). Design/UI-test fixtures still pass `squareDestination` and keep the push. Contract test `Tests/ContractChecks/test_mp_nav_inbox_empty_feed.py`. Level B (inbox), navigation only. Not compiled here | fixed |

## Re-scan 11-28 11:xx — sweep ffeef67c7 login-player (merged combined-r7 at ffeef67c7)

Merged `origin/ui/combined-r7` (xcstrings: both sides' keys). Sweep ffeef67c7 mp-nav sheets (en / zh-Hans): inbox, ia-tabs, onboarding-1, welcome read correctly. No coordinator row for mp-nav. Item 3 (MP-account sync note) still blocked: `api/login/wechat/app` has no mini-program-origin field in the app models yet.

| MP edge → native | screenshot | before | after | status |
|---|---|---|---|---|
| MP login (`pages/login`, P27/P33 sign-in) → App/LoginView.swift `appleSignInSection` | `login-player` en + zh-Hans: 通过 Apple 登录 / Sign in with Apple drawn at 50 % alpha above the bright phone button | the section rendered whenever Apple was approved, but `AuthChannelAppleButton` disables itself (alpha 0.5) when no `AuthChannelServing` is behind the coordinator (`canStart` needs `isConfigured`), so a build with Apple approved and no service showed a dead, washed-out button | Apple renders only when approved **and** a sign-in service exists (P27: gated channel renders nothing). `LoginFixture` (App/DesignFixtures/OnboardingFixtures.swift) now passes an offline stub service (every call throws `notConfigured`, no network) so the sweep shows the shipped enabled black/white Apple button. Pin: Tests/ContractChecks/test_auth_entry_parity.py:59. Level A (sign-in), no section/order change. Not compiled here | fixed |

## Re-scan 11-28 12:xx — P1-1 follow-ups after the `fix/1128-wechat-login` merge (merged combined-r7 at 3348aa51f)

Merged `origin/ui/combined-r7` (xcstrings: theirs block; `test_auth_entry_parity` keeps both pins — Apple needs a service, P33 China order). No coordinator row for mp-nav; item 3 (MP-account sync note) still blocked: `api/login/wechat/app` (`WeChatAppAuthService.Envelope`, Core/WeChatAppAuth.swift:83) has only `code` / `token` / `data`, no mini-program-origin field. Contract-cleanup row `/api/compliance/usage-records` was closed at 21:0x (Settings row removed). The fix worker's P1-1 (`AppUniversalLinkRouter`, `AppSession+AppLinks.swift`, `QUESTIFY_APP_LINK_DOMAIN`) is the lane's follow-up now.

| MP edge → native | before | after | status |
|---|---|---|---|
| MP share cards / WeChat SDK Universal Link (`/app/*`) → `docs/release/aasa.json` | two AASA files had drifted: `aasa-template.json` (the one owner-values.md:100 deploys) claims `/app/*` first, but the team-ID-filled `aasa.json` did not, so a copy taken from it would not open `/app/activity/<id>` links nor return the WeChat SDK to `/app/<AppID>/oauth` | `aasa.json` regenerated from the template with `TEAMID` → `9VHY8N755R`; same component list and order | fixed |
| US sign-in (P33: Apple → phone +1) → App/LoginView.swift `signInChannelSections` | phone was drawn non-prominent whenever Apple was approved, but since 11:xx Apple renders only with a sign-in service behind it, so a US build with Apple approved and no service showed only a secondary phone button (no primary action) | `appleShown(_:)` = the same test as `appleSignInSection`; phone is prominent when Apple is not on screen. Level A (sign-in), no section/order change. Not compiled here | fixed |

## Re-scan 11-28 13:xx — coordinator sweep 07:45 (build 3348aa51f) `login-player` (merged combined-r7 at 8952067e9)

Merged `origin/ui/combined-r7`. Sweep 3348aa51f predates 8b1016b7b (Apple only with a service behind it, offline stub in the fixture), so its grey pill is the old build; this run closes the rest of the row. Item 3 (MP-account sync note) still blocked on the backend field.

| MP edge → native | screenshot | before | after | status |
|---|---|---|---|---|
| MP login (P33 sign-in) → App/AuthChannelAppleButton.swift, App/LoginView.swift | `login-player` en + zh-Hans (sweep 07:45): Sign in with Apple is a grey, disabled-looking pill; "keep it enabled and ask for consent on tap" | the system button got `isEnabled = canStart && verified` + alpha 0.5, so any busy moment (or a missing agreement, which hid Apple and disabled phone) left a dimmed or absent control | the Apple button is always the enabled black / white system button while offered (`isEnabled` = configuration verified; busy taps are ignored in `signIn(_:)` and the progress row shows). Without the agreement on record, Apple and phone both stay on screen and enabled; a tap opens the same agreement sheet as the inline row (`LoginConsentPrompt`, `UsageConsentGateView`), agreeing records it and the player taps again. US order Apple → phone +1, CN WeChat → phone → Apple unchanged. Pin: Tests/ContractChecks/test_auth_entry_parity.py (consent asked on tap, Apple checks consent before `canStart`). Level A. Not compiled here | fixed |

## Re-scan 11-28 14:xx — MP home QR scenes (merged combined-r7 at 70917c058)

Merged `origin/ui/combined-r7`. Sweep still build 3348aa51f (mp-nav sheets checked at 13:xx); no new coordinator row for mp-nav after 07:45. Item 3 (MP-account sync note) still blocked: `api/login/wechat/app` (`WeChatAppAuthService.Envelope`) has no mini-program-origin field. Next edge without a row: the scene codes MP home consumes before anything else.

| MP edge → native | before | after | status |
|---|---|---|---|
| `pages/index/index?scene=` QR scenes (index.js:298 `consumeDoorScene` before the inviter read; :353-375; utils/game-door-entry.js `tp.` / `ac.` / `sh.` / `tm.` / `th.`) → Core/NativeNavigationCompletion.swift `homeScene` / `homeScenePath`, App/MPParityDeepLinkEntry.swift `homeScene(_:)` | every non-hex scene became a door intent; `DoorParsing.scene` rejects it, so a 本主题二维码 / 活动码 / 店铺码 / 队伍码 link (`chein://mp/…`, universal link, notification `page`) opened 首页 and lost the target | `tp.<id>` → topic detail (`/pages/topic/index/index?id=`), `ac.<id>` → official activity detail, `sh.<id>` → `pages/userinfo/userinfo?userId=&tab=about`, `tm.<6-char / 22-char>` → team join, `th.<22 b64url>` → team join with the restored 32-hex code; each re-parsed through the normal page parser so it lands like a direct link. MP drops the inviter on these (redirect before read), native does the same. `rc.` (merchant 招商位置, out of scope) and the 32-hex door code keep the door path. Unit test `DoorReferralTests.testMiniProgramHomeQRScenesOpenTheirPage`. Level: navigation only, no section/order change. Not compiled here | fixed |

## Re-scan 11-28 14:3x — planning-audit mp-nav rows (merged combined-r7 at 70917c058)

Merged `origin/ui/combined-r7` (clean). Sweep still build 3348aa51f (its `login-player` row closed at 13:xx). No new coordinator row for mp-nav; item 3 (MP-account sync note) still blocked: `WeChatAppAuthService.Envelope` has no mini-program-origin field. Worked the planning audit (`audit/1128-plan`) rows tagged mp-nav.

| audit row | MP → native | finding | status |
|---|---|---|---|
| H-16 `/api/compliance/usage-records` (contract cleanup, mine) | no MP caller → `Core/UsageConsentRead.swift:38`, `App/UsageConsentReadView.swift` | Release never sends it: `UsageConsentReadSettingsEntry` has no caller since the Settings row went (21:0x), and `makeUsageConsentReadCoordinator` is only reached from that view. Deleting the reader retires ~30 CI-required methods (`tools/current_ci_manifest.json` `required_current_methods`: UsageConsentHistoryHostTests / UsageConsentHistoryJourneyTests), which needs a coordinator retirement entry | verified unreachable; deletion → coordinator |
| M-08a IM tabs | `subpackageB/pages/im/list` 收件箱 / 发件箱 (index.js:263-291) → App/MessagingHomeView.swift:23-53 | already 收件箱 (received invites + every conversation) / 发件箱 (sent invites only), in MP order; the audit row read an older file | verified, no change |
| M-17d public profile 私信 | — | owned by `fix/1128b-club-mine` #10 (merged) | n/a (fix worker) |
| M-08c rich cards (location / route / signup) | `subpackageB/pages/im/chat` index.wxml:64-91, index.js:1077-1094: tapping a route / signup card opens `/pages/topic/index/index?id=`; a location card opens navigation (`openAddress`, foot 导航过去) → App/MessagingHistoryView.swift `messageRowLink`, App/NativeR2/Social/MessagingCardAnswers.swift `MessagingCardTap` | every card bubble pushed the message detail page first; the route preview there is not tappable, so the topic was never reachable from the card, and the location needed two taps to reach a map that cannot navigate | route / signup card → `cardRoute = .topic(id)` (the same `TopicDetailView` push the card answers use); location card with valid coordinates → Apple Maps (`MKMapItem.openInMaps`). Cards with inline answers, polls, media and text keep the detail push. Not done: MP sends a signup card whose topic is gone to 票夹 (index.js:1087); native shows the topic page's own unavailable state. Level B (inbox/chat), navigation only. Not compiled here | fixed (partial) |

## Re-scan 11-28 15:xx — M-08c signup card whose topic is gone (merged combined-r7 at 3dcab5af8)

Merged `origin/ui/combined-r7` (clean). No new coordinator row for mp-nav; IM read cursor (backend audit row) already fixed (row above). Item 3 (MP-account sync note) still blocked: `WeChatAppAuthService.Envelope` has no mini-program-origin field. This run takes the carried partial of M-08c.

| MP edge → native | before | after | status |
|---|---|---|---|
| `subpackageB/pages/im/chat` signup card tap with an unreadable topic (index.js:1084-1088, P-36: "票本身仍有效 —— 带去票夹") → App/MessagingHistoryView.swift `openCardTopic`, App/NativeR2/Social/MessagingCardAnswers.swift `MessagingCardRoute.signupTopic`, App/TopicDetailView.swift `TopicDetailIssueState` | the signup card pushed the topic; when the topic was 下架 / refused the page showed only 返回, so the still-valid ticket was not reachable from the card | a signup card pushes `.signupTopic(id)`; the topic page gets `unavailableWallet` (`pageDestination("subpackageMember/signup/index")` = the shared `SessionTicketWalletHost`). If the topic read is refused, the `ContentUnavailableView` says 你的票仍然有效，可以在票夹里查看 / "Your ticket is still valid…" and offers 去票夹 (`.borderedProminent`, pushed) above 返回. Route cards and every other topic entry are unchanged (no wallet action). Native cannot know the topic is gone before the push (MP preloads `topicCache`), so the wallet is one tap from the topic's unavailable state instead of a direct redirect. New key `mpfresh.topic.refused.ticketValid` (en + zh-Hans). Level B, navigation only. Not compiled here | fixed |

## Re-scan 11-28 16:xx — MP place links `poi-detail?poiId=` (merged combined-r7 at 882fca768)

Merged `origin/ui/combined-r7` (clean). Sweep build 0446d1c4f mp-nav sheets (en / zh-Hans: `d2-inbox`, `ia-tabs`, `login-player`, `onboarding-1`, `welcome`) read correctly; no coordinator row for mp-nav. Item 3 (MP-account sync note) still blocked: `WeChatAppAuthService.Envelope` has no mini-program-origin field. Next edge without a row: MP share paths (`onShareAppMessage` `path:`) checked key by key against `MiniProgramPageLink` / `NativeNavigationContract`; every path parses except the place card.

| MP edge → native | before | after | status |
|---|---|---|---|
| MP place link `/subpackageRoam/poi-detail/index?poiId=<cityNodeId>` (poi-detail/index.js:4 "一旦上线即长期契约", :27 onLoad; share `utils/place-share.js`, mylike.js:435 / :680) → Core/NativeNavigationCompletion.swift (`.content(.poi)`), Core/MiniProgramPageLink.swift (rule), Core/PublicContentShareLink.swift `poi(id:)` / `poiCopyText` | inbound: only `?id=` was accepted (`identifiedPages`), so an MP place share card, universal link, `chein://mp/…` or notification `page` with `poiId` was rejected → route error. Outbound: the app's place share sent `?id=`, which the MP page reads as no poiId → 找不到这个节点 | inbound: a lone canonical `poiId` is the same `.content(.poi)` as `?id=`; the `chein://mp` / notification rule accepts exactly one of `id` / `poiId` (screen already reads `poiId ?? id`, MPReviewedPageScreen.swift:257). Outbound share + copy text use `?poiId=` (parsed back before it is offered). AASA comment updated (path unchanged). MP `?merchantId=` fallback (legacy merchant profile link) stays unrouted: merchant out of scope. Test `PublicContentShareLinkTests.testPlaceShareUsesTheMiniProgramPoiIdAndBothSpellingsParse`. Level B, navigation only, no section/order change. Not compiled here | fixed |

## Re-scan 11-28 16:xx — team invite share link (merged combined-r7)

Merged `origin/ui/combined-r7`. Sweep build 0446d1c4f mp-nav sheets (welcome, login-player, onboarding-1, ia-tabs, d2-inbox; en + zh-Hans) clean, no coordinator row for mp-nav after 07:45. Item 3 (MP-account sync note) still blocked on the backend field. Next P1-1 share edge without a row: planning audit T-02.

| MP edge → native | before | after | status |
|---|---|---|---|
| `pages/team/detail` 分享 (index.js:539-548 `onShareAppMessage` path `/pages/team/join/index?code=`, link carries only the code) → Core/PublicContentShareLink.swift `teamInvite(code:)`, App/TeamComponents.swift `TeamInvitePreview` 分享邀请码 | the share sent the bare code text; the receiver had to find the code entry and type it | shares `https://www.chengyinhub.com/pages/team/join/index?code=<code>` as text with the team title as preview (one `ShareLink`, pin in test_team_contracts.py updated), kept only when `UniversalLinkParser` reads it back as the same `.teamInvitation` (no team id, no member data, as the MP). Opening it lands on the read-only invitation preview (`NativeNavigationContract` `/pages/team/join/index`). Falls back to the code text when the origin is not the reviewed host. Unit test `PublicContentShareLinkTests.testTeamInviteShareIsTheMiniProgramJoinLinkThatParsesBack`. Level: navigation only, no section/order change. Not compiled here | fixed |

## Re-scan 11-28 17:xx — city orienteering share edges (merged combined-r7)

Merged `origin/ui/combined-r7` (clean). Sweep index still build 0446d1c4f (mp-nav sheets clean, no coordinator row for mp-nav after 07:45). Item 3 (MP-account sync note) still blocked: `WeChatAppAuthService.Envelope` (Core/WeChatAppAuth.swift:83) has no mini-program-origin field. Next P1-1 share edges without a row: the app's outbound `ShareLink`s checked against every MP `onShareAppMessage` path; two still shared text without the MP link.

| MP edge → native | before | after | status |
|---|---|---|---|
| `pages/activity/detail` 分享 (MP `onShareAppMessage` → `buildActivityShare`, path `?id=`) → App/NativeR2/CityOrientation/CityOrientationEventDetailList.swift action pill 分享 (city-orienteering event detail) | shared only "name · time" text: the receiver could not open the event | shares "name · time" + the `PublicContentShareLink.activity(id:)` universal link (same link as the toolbar share card); text only when the link would not parse back | fixed |
| `pages/team/detail` 分享 (index.js:540-548 path `/pages/team/join/index?code=`) → App/NativeR2/CityOrientation/CityOrientationTeamLobbyView.swift bottom-bar 邀请队友 | shared the bare 6-char code | `PublicContentShareLink.teamInvite(code:)` link with the team title as preview, falling back to the code — the same item as `TeamInvitePreview` (T-02 row above) | fixed |

Tests: existing `PublicContentShareLinkTests.testActivityShareCarriesTheParsedActivityLink` / `testTeamInviteShareIsTheMiniProgramJoinLinkThatParsesBack` cover both builders. Level B, navigation only, no section/order change. Not compiled here.

## Re-scan 11-28 18:xx — play finish share link (merged combined-r7 89a55cd24)

Merged `origin/ui/combined-r7` (clean). Sweep index still build 0446d1c4f (mp-nav sheets clean); no coordinator row for mp-nav after 07:45; Contract-cleanup `/api/compliance/usage-records` closed (21:0x / H-16). Item 3 (MP-account sync note) still blocked on the backend field. B receipt read: no overlap. Next outbound share edge without a row: the play finish screens.

| MP edge → native | before | after | status |
|---|---|---|---|
| `subpackageJourney/pages/settle` 分享 (index.js:264-271 `onShareAppMessage`: referral landing when a token is issued, else `/pages/topic/index/index?id=<topicId>`) → App/PlayExperienceView.swift `cityFinishSummary` / medal screen, App/NativeR2/CityOrientation/CityOrientationFinishSummaryView.swift (toolbar 分享 + per-medal share), App/DesignSystem/CYMedalStack.swift `CYMedalScreen` share pill | shared only "我在…通关" text: the receiver could not open the topic | `PlayExperienceView.finishShareURL` = `PublicContentShareLink.topic(id:)` from the run's `result.topicID` (the MP fallback path; the app issues no referral here), shared with the same text as the message; text alone when there is no topic id / reviewed origin. Identifiers and layout unchanged. Level B, navigation only, no section/order change. Not compiled here | fixed |

## Re-scan 11-28 19:xx — official event / route share links (merged combined-r7)

Merged `origin/ui/combined-r7` (clean). Sweep index still build 0446d1c4f (mp-nav sheets clean); no coordinator row for mp-nav after 07:45. B receipt read: its four rows (topic 编辑 push, activity → 票夹 push, square 试玩, Welcome ⋯ 设置) are marked done above "(B lane)". Item 3 (MP-account sync note) still blocked on the backend field. K30 (Cursor deep links) has no branch yet; this row only touches outbound share builders. Next outbound share edges without a row: the two `CatalogShareCardView` callers that passed no `link`.

| MP edge → native | before | after | status |
|---|---|---|---|
| `pages/activity/official-detail` 分享 (index.js:651-658 `onShareAppMessage` path `/pages/activity/official-detail/index?id=`) → App/OfficialEventDetailView.swift share card, Core/PublicContentShareLink.swift `officialEvent(id:)`, docs/release/aasa.json + aasa-template.json | the share card sent only the rendered image (no way back to the event); the AASA did not claim `/pages/activity/official-detail/index`, so a web link would open Safari | card gets `link:` = the https MP path (kept only when it parses back, `reviewedPage`), shown as the card's 分享链接 action like activity detail; AASA claims the path in both files (same position in each) | fixed (not compiled here) |

Gates: scaffold ok, a11y 0 new, ratchet 46 / baseline 46 / new 0, design consistency PASS, missing string keys 0, en strings blocking 0.
| `subpackageRoam/official-route` 分享 (index.js:9 `SHARE_PATH`, :57-60) → App/OfficialRouteViews.swift share card, `PublicContentShareLink.officialRoute(id:)` | image only | same `link:` with `?id=<routeID>` (canonical digits only, as MP onLoad `/^\d{1,18}$/`); AASA already claimed the path | fixed (not compiled here) |

Gates: scaffold ok, a11y 0 new, ratchet 46 / baseline 46 / new 0, design consistency PASS, missing string keys 0, en strings blocking 0.

Test: `PublicContentShareLinkTests.testOfficialEventAndRouteSharesCarryTheMiniProgramLinkThatParsesBack`. Level B (detail pages), navigation only, no section/order change.

## Re-scan 11-28 20:xx — widget / Control Center check-in target (merged combined-r7)

Merged `origin/ui/combined-r7` (clean). Sweep index still build 0446d1c4f (mp-nav sheets clean); no coordinator row for mp-nav after 07:45. B receipt read: no new rows. Item 3 (MP-account sync note) still blocked on the backend field. Every MP `onShareAppMessage` page now has a row (journey report/settle carry the referral + topic fallback; growthcenter and the order list share nothing in the MP). Next external entries without a row: widget, Live Activity and Control Center targets, checked one by one against `MiniProgramPageLink` and the MP page each lands on.

| entry → MP page | before | after | status |
|---|---|---|---|
| Control Center 签到 / "Check in" (`QuestControlRoute.checkIn`, Core/QuestWidgetControlIntent.swift; description "Open the activities you joined to check in") → MP 入场码 = `subpackageMember/signup/index` (票夹, signup/index.json uses `cy-dot-qr`) | opened `pages/activity/list/index` = 官方活动 (MP nav title 官方活动, a browse list with no ticket or entry code) | `subpackageMember/signup/index`: lands on 票夹 pushed on 首页 through `MPNotificationTapRouter` (same host as the landed wallet link) | fixed |
| event-countdown widget without a ticket id (`QuestWidgetBoard.ticket(nil)` → `myActivities`, Core/QuestWidgetBoard.swift) | `chein://mp/pages/activity/list/index` (官方活动) | `chein://mp/subpackageMember/signup/index` (= `QuestWidgetLinks.wallet`), where the joined event's pass is | fixed |
| passport / stories / wallet widget links, Live Activity roam / event, team-invite plan link `pages/team/detail/index?teamId=` (MP onLoad `options.teamId`), club / messages / roam-history board links | all parse (`MiniProgramPageLink` rules :37, :129, :158, :204) | unchanged; parse now pinned for every `QuestWidgetLinks` / `QuestPlanLinks.team` URL | verified |

Test: Tests/CoreTests/QuestWidgetBoardTests.swift (`myActivities == QuestWidgetLinks.wallet`; every widget link parses). Navigation only, no section/order change. Not compiled here.

## Run 11-28 16:xx — half split (merged combined-r7 a7c956335)

Merged `origin/ui/combined-r7` (clean). Sweep build c4e43841a, mp-nav sheets: zh-Hans `d2-inbox` inline 消息, `ia-tabs` large 首页, `login-player` (phone + system black Sign in with Apple, one mark), `onboarding-1`, `welcome` all read correctly; en `welcome` tile is the black launch frame (logo only), the same sweep warm-up issue the 15:50 sweep lists for mp-roam: a sweep timing item for the coordinator, not an app change. No coordinator row for mp-nav after 07:45.

Open rows in file order (half split, "B lanes: collision fix" 15:45): (1) "漫游护照与工具" hub sheet (line 40), A half; (2) "3. MP-account sync note", B half (still blocked: `WeChatAppAuthService.Envelope` has no mini-program-origin field). Row (1) is kept by owner Q9 (map home) and stays with the coordinator: no code change to make.

Scan for edges without a row: every non-merchant MP page in `app.json` is either accepted by `MiniProgramPageLink.reviewedPages` or is `pages/playkit|publishkit/index/index` (MP coverage exemptions, no share/notification path) or `pages/club/settlement|payout-receiver/index` (owner money pages reached only by in-app navigateTo; `MPParityRoute` already opens them in-app). The full inbound catalog (https, `/app/`, `chein://`, `chengyin://` spellings for 174 pages) is Cursor K30 (`cursor/1128-deep-links`), so this lane does not duplicate it. Order card 立即支付 / 取消 sheet (ProfileOrdersView.swift:225) checked: an action sheet over the list, while the row itself pushes the order detail (MP orderinfo navigateTo): OK.

**Half done** (A half = one row, kept by owner decision). Run stopped.

## Run 11-28 (half-hourly) — merged combined-r7 543d9033b

Merged `origin/ui/combined-r7` 543d9033b (clean). Brief re-read: no coordinator finding for mp-nav after 07:45; sweep index still build c4e43841a (mp-nav sheets read correctly, as the run above). No `cursor-k50-p*` lane-layout receipts exist yet; new `cursor-k40-*` and `cursor-1128-dynamic-type` receipts carry no mp-nav row asking for a change (dynamic-type: IM inbox "No change asked"). Open rows unchanged: (1) "漫游护照与工具" hub sheet (A half, kept by owner Q9, coordinator); (2) "3. MP-account sync note" (B half, blocked on the backend field). Inbound deep-link catalog stays with K30.

**Half done** (A half unchanged). Run stopped.

## Run 11-28 ~17:xx UTC (hourly) — merged combined-r7 2b6ff8700

Merged `origin/ui/combined-r7` 2b6ff8700 (clean). Brief re-read: no coordinator finding for mp-nav after 07:45; sweep index still build c4e43841a (mp-nav sheets clean). No `cursor-k50-p*` lane-layout receipts on any branch yet. B receipt read: no new rows. Open rows unchanged: (1) "漫游护照与工具" hub sheet (A half, kept by owner Q9, coordinator); (2) "3. MP-account sync note" (B half, blocked on the backend field).

**Half done** (A half unchanged). Run stopped.

## Run 11-28 ~17:3x UTC (half-hourly) — coordinator sweep 17:30 (build 2fc0feb24), merged combined-r7

| finding → file | before | after | status |
|---|---|---|---|
| 17:30 P2 mp-nav en Home: "Home" with a lone house glyph (`en-ia-tabs.jpg`; same in `zh-Hans-ia-tabs.jpg`) → App/DesignFixtures/IAFixtures.swift `IATabsFixture` | each tab root's body was its tab SF Symbol alone, centred under the large title: reads as a broken page | the frame is the tab-root loading state: three redacted placeholder cards (cover block + `CYSkeletonBlock` headline/footnote lines on `.background.secondary`), one VoiceOver element "加载中… / Loading…"; large top-left title, tab bar and night overlay unchanged | fixed (fixture only; real Home loading is mp-home / mp-states) |

Other 17:30 rows (sign-in Apple button in zh, launch-logo state fixtures, search logo overlay) are mp-states. Open rows unchanged: (1) "漫游护照与工具" hub sheet (A half, owner Q9, coordinator); (2) "3. MP-account sync note" (B half, blocked on the backend field). Not compiled here.

## Run 11-28 ~18:xx UTC (hourly, A lane) — merged combined-r7

Merged `origin/mp/r3-nav` and `origin/ui/combined-r7` (clean). Sweep index still build 2fc0feb24; its only mp-nav finding (17:30 P2 `ia-tabs` lone glyph) is fixed above. No `cursor-k50-p*` lane-layout receipt exists on any branch yet. B receipt read: "3. MP-account sync note" marked done here "(B lane)" (Cursor K40 `0c3aaee3e`). Open rows in file order: (1) "漫游护照与工具" hub sheet (line 40) → A half, kept by owner Q9 (map home), coordinator decision; no code change to make.

**Half done** (A half = one row, owner decision). Run stopped.

## Run 11-28 ~18:4x UTC (half-hourly, A lane) — merged combined-r7, sweep b954de71c

Merged `origin/ui/combined-r7` (clean). Brief re-read: no coordinator finding for mp-nav after 17:30 (fixed above); 18:30 sweep has none for mp-nav. Contract cleanup `/api/compliance/usage-records` and the 00:30 `readCursor` row stay closed. No `cursor-k50-p*` lane-layout receipt exists (only `k50-r*`, none naming mp-nav). B receipt: no new rows. Sweep b954de71c sheets read (`mp-nav/sheet-en.jpg`, `sheet-zh-Hans.jpg`): inbox, `ia-tabs` skeleton, login, onboarding, welcome all clean except one en string.

| finding → file | before | after | status |
|---|---|---|---|
| `en-login-player.jpg` 欢迎回来 sheet subtitle → Resources/Localizable.xcstrings `auth.login.subtitle` (en) | "Pick up your stamps trails where left off." (missing "and" / "you": broken English) | "Pick up your stamps and trails where you left off." (matches zh 继续你的印章与路线。); zh unchanged, key unchanged | fixed |

Open rows unchanged: (1) "漫游护照与工具" hub sheet (A half, owner Q9, coordinator). **Half done.**

## Run 11-28 ~19:xx UTC (hourly, A lane) — merged combined-r7 51f0d6476

Merged `origin/ui/combined-r7` 51f0d6476 (clean). Brief re-read: no coordinator finding for mp-nav after the 17:30 `ia-tabs` P2 (fixed); sweep index still build b954de71c (mp-nav sheets reviewed last run; en login subtitle fixed). No `cursor-k50-p*` lane-layout receipt on any branch. B receipt (196510b72): no new rows. Open rows in file order: only (1) "漫游护照与工具" hub sheet (A half, kept by owner Q9, coordinator).

**Half done.** Run stopped.

## Run 11-28 ~19:3x UTC (half-hourly, A lane) — merged combined-r7 021045941

Merged `origin/ui/combined-r7` 021045941 (clean). Brief re-read: no coordinator finding for mp-nav after the 17:30 `ia-tabs` P2 (fixed); sweep index still build b954de71c (mp-nav sheets reviewed at 18:4x). No `cursor-k50-p*` lane-layout receipt on any branch (only `k50-r01/03/04/08/09/10`, none naming mp-nav). B receipt (196510b72): no new rows.

New principle P43 (notification rows, handoff `a6c51df60`) checked against the area ("Next round" item 1): the MP player app has no 消息 → 通知 list page. System notices arrive as conversations in `subpackageB/pages/im/list` (tabs 收件箱 / 发件箱, rows already carry unread badges and land on the conversation), and the only `notify/index` in `app.json` is the club-owner page (`pages/club/notify`, mp-club). OWNER RULE: no section the MP does not have, so no new notification list is built here. Left for the coordinator: whether P43 should reshape the inbox's system-conversation rows (type badge + object cover) or wait for a backend notification feed.

Open rows in file order: only (1) "漫游护照与工具" hub sheet (A half, kept by owner Q9, coordinator). **Half done.** Run stopped.

## Run 11-28 ~20:xx UTC (hourly, A lane) — merged combined-r7 23ef67d4a, sweep 5b16a41b8

Merged `origin/ui/combined-r7` 23ef67d4a (clean). Brief re-read: no coordinator finding for mp-nav after the 17:30 `ia-tabs` P2 (fixed). New sweep build 5b16a41b8 (19:44Z) read: `mp-nav/sheet-en.jpg`, `sheet-zh-Hans.jpg`. Inbox (inline 消息 / Messages, 收件箱 / 发件箱 segmented, one-line names and previews, 官方 chip, mute mark, unread badge), `ia-tabs` large 首页 / Home with skeleton cards, login (zh: phone → Apple; en: Apple → phone; one mark; footnote links, P33 order with WeChat hidden on the simulator), onboarding (Chein / 城瘾, fog disc) and welcome (route snippet, three value rows, 创建账号 / 先逛一逛) all read correctly in both languages. No `cursor-k50-p*` lane-layout receipt exists on any branch (only `cursor/1128-k50-r01…r10`). B receipt (231e55895): no new rows.

For the coordinator (not changed here, safety decision outside this lane): every inbox row shows 打开会话查看消息 / "Open to read messages" instead of the MP's last-message preview (`im/list/index.js:352 fmtPreview`: lastMsgText, [图片] for type 2). `Core/MessagingContracts.swift:107-110` deliberately drops `lastMsgText` because the conversation response has no recall/blocked status for it. Restoring the MP preview needs either a backend status field on the conversation row or an owner decision to accept the risk.

Open rows in file order: only (1) "漫游护照与工具" hub sheet (A half, kept by owner Q9, coordinator). **Half done.** Run stopped.

Branch note for the coordinator: while this run was in progress, `origin/mp/r3-nav` moved from d37453ed7 to 2e4a4df18 ("fix: refuse prediction settle while the merchant center is off"). The push merged other lanes' commits (mp-home, mp-club, mp-activity, en-layout, mp-states, mp-publish, mp-mine, mp-journey) that are not in `ui/combined-r7` 23ef67d4a. Merging `ui/combined-r7` on top of it conflicts in 14 files owned by other lanes (DesignFixtureRegistry.swift, project.pbxproj, check_design_consistency.py, test_workshop_paid_reentry_closure.py, other lanes' receipts). Those files are outside this lane, so this run does not resolve them. This commit adds only this receipt section on top of 2e4a4df18, and the combined-r7 merge waits for the coordinator.

## Run 11-28 ~20:3x UTC (half-hourly, A lane) — sweep 620ee83b0

Fetched; branch at `origin/mp/r3-nav` 4d77ec969. Brief re-read (through K60, 20:00): no coordinator finding for mp-nav after the 17:30 `ia-tabs` P2 (fixed); contract cleanup `/api/compliance/usage-records` stays closed. New sweep build 620ee83b0 (20:16Z) read: `mp-nav/sheet-en.jpg`, `sheet-zh-Hans.jpg`. Inbox, `ia-tabs` skeleton, login (zh phone → Apple; en Apple → phone), onboarding and welcome unchanged and clean in both languages. Minor en note: the 官方 / "Official" row truncates the sample name ("Sample conversati…") at 375 pt; fixture-only long name, kept. No `cursor-k50-p*` or `cursor-k60-a*` lane-layout receipt exists on any branch. B receipt (231e55895): no new rows.

Merge of `origin/ui/combined-r7` 5fd651c3f still conflicts in 14 files owned by other lanes (their receipts, `tools/check_design_consistency.py`); aborted again, merge waits for the coordinator (see the 20:xx branch note).

Open rows in file order: only (1) "漫游护照与工具" hub sheet (A half, kept by owner Q9, coordinator). **Half done.** Run stopped.

## Run 11-28 ~21:xx UTC (hourly, A lane) — fast-forward to combined-r7 8dccab524

Fetched; `origin/ui/combined-r7` 8dccab524 already contains `origin/mp/r3-nav` 64bbefac0, so the branch fast-forwards to it (the 20:xx branch-note conflict is resolved upstream by the coordinator; nothing left to merge). Brief re-read through the 20:40 sweep (build 620ee83b0): no coordinator finding for mp-nav after the 17:30 `ia-tabs` P2 (fixed); the sweep index is still build 620ee83b0, whose mp-nav sheets were read last run as clean. `cursor-k50-p01.md` is now on the branch: its Lane-layout rows are mp-home (banner, 附近活动 cards, theme card), mp-club (`talent/list` bell position: the native trailing bell on the system bar is what OWNER RULE 2 asks for, so no nav change), mp-publish, mp-roam and mp-journey; none is mp-nav. No `cursor-k60-a*` receipt exists. B receipt (ea9003b7f): no new rows.

Open rows in file order: only (1) "漫游护照与工具" hub sheet (A half, kept by owner Q9, coordinator). **Half done.** Run stopped.

## Run 11-28 ~21:3x UTC (half-hourly, A lane) — merged combined-r7 8dd98efc6, sweep 8dccab524

Fetched; branch at `origin/mp/r3-nav` 3021d163b, merged `origin/ui/combined-r7` 8dd98efc6 (clean). Brief re-read through the 21:30 sweep: no coordinator finding for mp-nav (the 21:30 rows are mp-mine and mp-roam). Sweep build 8dccab524 (21:09Z) read: `mp-nav/sheet-en.jpg`, `sheet-zh-Hans.jpg`. Inbox, `ia-tabs` skeleton, login (zh phone → Apple; en Apple → phone; one mark), onboarding and welcome are unchanged and clean in both languages. New `cursor-k50-p02.md` / `p03.md` lane-layout rows are play/activity pages (mp-journey, mp-activity); none is mp-nav. No `cursor-k60-a*` receipt exists. B receipt (ea9003b7f): no new rows.

Open rows in file order: only (1) "漫游护照与工具" hub sheet (A half, kept by owner Q9, coordinator). **Half done.** Run stopped.

## Run 11-28 ~22:0x UTC (hourly, A lane) — merged combined-r7 f2154c521

Fetched; merged `origin/ui/combined-r7` f2154c521 into `origin/mp/r3-nav` e3d2515d4 (clean). Brief re-read through the 21:30 sweep: no coordinator finding for mp-nav (21:30 rows are mp-roam / mp-home). Sweep index still build 8dccab524 (mp-nav sheets read at 21:3x: inbox, `ia-tabs` skeleton, login, onboarding, welcome clean in both languages). `cursor-k50-p01…p03` carry no mp-nav lane-layout row; no `cursor-k60-a*` receipt exists. B receipt (7498f3dbd): B half empty, no new rows.

Open rows in file order: only (1) "漫游护照与工具" hub sheet (A half, kept by owner Q9, coordinator). **Half done.** Run stopped.

## Run 11-28 ~22:3x UTC (half-hourly, A lane) — merged combined-r7 73d203359, sweep c6cb00e69

Fetched; merged `origin/ui/combined-r7` 73d203359 into `origin/mp/r3-nav` 938108247 (clean). Brief re-read through the 22:30 sweep: no coordinator finding for mp-nav (22:30 rows are mp-club / mp-states). New sweep build c6cb00e69 (22:13Z) read: `mp-nav/sheet-en.jpg`, `sheet-zh-Hans.jpg`. Inbox (inline title, 收件箱 / 发件箱 segmented, unread badge, 官方 chip, mute mark), `ia-tabs` large 首页 / Home with skeleton cards, login (zh phone → Apple; en Apple → phone; one mark; footnote links), onboarding and welcome are unchanged and clean in both languages. Still no mp-nav lane-layout rows in `cursor-k50-p01…p03`, and no `cursor-k60-a*` receipt exists. B receipt: none on `origin/mp/r3-nav-b` 7498f3dbd, so nothing new there.

Open rows in file order: only (1) "漫游护照与工具" hub sheet (A half, kept by owner Q9, coordinator). **Half done.** Run stopped.

## Run 11-28 ~23:xx UTC (hourly, A lane) — merged combined-r7 c0c30b746

Fetched; merged `origin/ui/combined-r7` c0c30b746 into `origin/mp/r3-nav` ddb8e82a9 (clean). Brief re-read through the 22:30 sweep: no coordinator finding for mp-nav (22:30 rows are mp-club / mp-states). Sweep index still build c6cb00e69 (mp-nav sheets read last run: inbox, `ia-tabs`, login, onboarding, welcome clean in both languages). `cursor-k50-p01…p03` carry no mp-nav lane-layout row; no `cursor-k60-a*` receipt on any branch. B receipt (6b4d33ae9): B half empty, no new rows.

Open rows in file order: only (1) "漫游护照与工具" hub sheet (A half, kept by owner Q9, coordinator). **Half done.** Run stopped.

## Run 11-28 ~23:3x UTC (hourly, A lane) — merged combined-r7 6778563ac, sweep 6778563ac

Fetched; merged `origin/ui/combined-r7` 6778563ac into `origin/mp/r3-nav` 489afe304 (clean). Brief re-read through the 22:30 sweep and the 00:30 backend field-audit rows: no open coordinator finding for mp-nav (`readCursor` and `/api/compliance/usage-records` were closed earlier). New sweep build 6778563ac (23:19Z) read: `mp-nav/sheet-en.jpg`, `sheet-zh-Hans.jpg`. Inbox (inline 消息 / Messages, 收件箱 / 发件箱 segmented, unread badge, 官方 chip, mute mark), `ia-tabs` large 首页 / Home with skeleton cards, login, onboarding (Chein / 城瘾 disc) and welcome are clean in both languages. Login button weights checked against `App/LoginView.swift:106-145` + `LoginOtherChannelsStyle` (:380): exactly one `.borderedProminent` per market. In en, Apple (system black) is first and phone uses `.bordered`. In zh, phone is prominent and Apple comes after it. That matches P33, so no change. No `cursor-k60-a*` receipt on any branch; `cursor-k50-p01…p03` carry no mp-nav row. B receipt (6b4d33ae9): no new rows.

Open rows in file order: only (1) "漫游护照与工具" hub sheet (A half, kept by owner Q9, coordinator). **Half done.** Run stopped.

## Run 11-29 ~00:xx UTC (hourly, A lane) — merged combined-r7 6498c4026

Fetched; merged `origin/ui/combined-r7` 6498c4026 into `origin/mp/r3-nav` 2f6a1f367 (clean). Brief re-read through the 23:40 sweep: no coordinator finding for mp-nav (23:40 rows are mp-journey / a11y-dt). Sweep index still build 6778563ac (mp-nav sheets read clean last run). No `cursor-k60-a*` receipt on any branch; `cursor-k50-p01…p03` carry no mp-nav row. B receipt (9d26dcf38): B half empty, no new rows.

Open rows in file order: only (1) "漫游护照与工具" hub sheet (A half, kept by owner Q9, coordinator). **Half done.** Run stopped.

## Run 11-29 ~00:3x UTC (half-hourly, A lane) — merged combined-r7 438272234, sweep beb1e5567

Fetched; merged `origin/ui/combined-r7` 438272234 into `origin/mp/r3-nav` 25cac0aae (clean). Brief re-read through the 11-29 00:30 sweep: no coordinator finding for mp-nav (00:30 rows are mp-club / mp-states; 23:40 rows are mp-journey / a11y-dt). Contract cleanup `/api/compliance/usage-records` and the `readCursor` field-audit row stay closed. New sweep build beb1e5567 (00:14Z) read: `mp-nav/sheet-en.jpg`, `sheet-zh-Hans.jpg`. Inbox (inline 消息 / Messages, 收件箱 / 发件箱 segmented, unread badge, 官方 chip, mute mark), `ia-tabs` large 首页 / Home with skeleton cards, login (zh phone → Apple; en Apple → phone; one mark; footnote links), onboarding (Chein / 城瘾 fog disc) and welcome (route snippet, three value rows, 创建账号 / 先逛一逛) are unchanged and clean in both languages. No `cursor-k60-a*` receipt on any branch; `cursor-k50-p01…p03` carry no mp-nav row. B receipt (9d26dcf38): B half empty, no new rows.

Open rows in file order: only (1) "漫游护照与工具" hub sheet (A half, kept by owner Q9, coordinator). **Half done.** Run stopped.

## Run 11-29 ~00:4x UTC (hourly, A lane) — merged combined-r7 7261f0bc4

Rebased onto the half-hourly run above (f5cad14da) and merged the newer `origin/ui/combined-r7` 7261f0bc4 (clean). Gates passed: a11y lint 0 new, contract ratchet 46 / baseline 46 / new 0, design consistency PASS. Sweep beb1e5567 mp-nav sheets re-read: unchanged and clean. No new coordinator finding, no new `cursor-k60-a*` / `k50-p*` mp-nav row, and the B receipt is unchanged.

Open rows: only (1) "漫游护照与工具" hub sheet (A half, owner Q9, coordinator). **Half done.** Run stopped.

## Run 11-29 ~01:xx UTC (hourly, A lane) — merged combined-r7 a9f578ff1; K50 A-half pages

Fetched; merged `origin/ui/combined-r7` a9f578ff1 into `origin/mp/r3-nav` 214c003a7 (clean). Brief re-read through the 00:40 re-plan and the 00:55 sweep: no coordinator finding for mp-nav. Sweep index still build 7261f0bc4 (its lanes are mp-home / mp-roam; mp-nav sheets read clean last run). The B receipt split the mp-nav K50 pages: (1) `subpackageA/pages/infomation`, (2) `subpackageA/pages/infomationdetail` are the A half; B already did (4) `im/list`. This run takes (1) and (2).

| A-receipt row | MP → native | sections (MP order) | gap → fix | status |
|---|---|---|---|---|
| K50 `subpackageA/pages/infomation/infomation` (spec `docs/mp-pages/subpackageA/pages/infomation/infomation.md`) | infomation.wxml:10-73 → App/SocialGuideViews.swift `SocialPlayGuideView`, App/SocialGuideTemplateSection.swift, App/SocialGuideXcxParity.swift `SocialGuideXcxModeRow`; host App/MPReviewedPageScreen.swift:306 | title 城瘾玩法 (inline, pushed) ✓ · three mode rows with 去看看 (switchTab 首页 / 漫游 via `leaveForTab`) ✓ · 现成玩法: loading (`ProgressView` with words, P10) ✓, failed ✓, empty 还没有上架的现成玩法 + 去发布广场 ✓, rows (cover, title, description, 已玩 N 次, 开始 → template detail) ✓, 更多玩法 only after rows ✓ · 玩法文档: loading ✓, failed 玩法文档加载失败 + 重试 ✓, unusable rows hidden (PG-085, `SocialInformation.isUsable`) ✓, empty 暂无玩法说明 ✓ · 玩法详情 in-page sheet that closes back to the list ✓ | **Gap:** the 现成玩法 failure button read 重试 / "Retry"; MP `retry="重新加载"` (wxml:34). → `action.reload` (重新加载 / "Reload", existing key). The docs failure keeps 重试 as the MP (wxml:62). Not changed: MP shows `tplError` as the failure subtitle; the native model keeps no message (mp-states owns the error copy). Level B. Contract pin `test_social_guide_templates.py:76` updated (stale pin of the old 重试 copy). Gates: a11y 0 new, ratchet 46/46 new 0, design PASS. Not compiled here | done → fixed |
| K50 `subpackageA/pages/infomationdetail/infomationdetail` (spec `.../infomationdetail.md`) | infomationdetail.wxml:9-44, js:138-163 → App/SocialGuideViews.swift `SocialInformationView`; host MPReviewedPageScreen.swift:319 | title 玩法详情 then the article title (js:90-94) ✓ · loading (one state, never with content) ✓ · missing param 链接已失效 + 返回 ✓ · not found 这篇玩法说明不在了 + 返回玩法列表 ✓ · error + retry ✓ · content: title, createTime (only when present), rich text with images/links in order ✓ · share = MP path `?id=` as universal link (row 399) ✓ | MP `onMissingBack` = navigateBack, falling back to redirectTo the list only when the page is the stack's first. A native landed page is always pushed on a tab root, so `dismiss()` is the same edge. No gap | done |

Open rows in file order: only (1) "漫游护照与工具" hub sheet (A half, owner Q9, coordinator); K50 A-half pages (1)–(2) done above. **Half done.** Run stopped.

## Run 11-29 ~02:xx UTC (half-hourly, A lane) — merged combined-r7 138b8572c

Fetched; merged `origin/ui/combined-r7` 138b8572c into `origin/mp/r3-nav` 989ed4207 (clean). Brief re-read through the 01:30 sweep: its mp-nav (zh-Hans) check reports no regressions (Messages with unread badge, sign-in, onboarding, welcome), and its only finding is mp-activity. Contract cleanup `/api/compliance/usage-records` stays closed. No mp-nav row in `cursor-k50-p01…p03`; no `cursor-k60-a*` receipt. B receipt unchanged: K50 (3) `im/chat` and (4) `im/list` done there; the A half (1)–(2) was done last run. Gates: a11y 0 new, ratchet 46 / baseline 46 / new 0, design consistency PASS.

Open rows: only (1) "漫游护照与工具" hub sheet (A half, owner Q9, coordinator). **Half done.** Run stopped.

## Run 11-29 ~01:4x UTC (hourly, A lane) — merged combined-r7 d70797fe2

Fetched; merged `origin/ui/combined-r7` d70797fe2 into `origin/mp/r3-nav` 1d617f3ae (clean). Gates: a11y 0 new, ratchet 46 / baseline 46 / new 0, design consistency PASS. Brief re-read through the 01:30 sweep: no coordinator finding for mp-nav. Sweep index still build b787844f1; `mp-nav/sheet-en.jpg` re-read (Messages inline + segmented + unread badge, Home large title with skeleton cards, login Apple → phone, onboarding fog disc, welcome): clean. No `cursor-k60-a*` receipt; `cursor-k50-p01…p03` carry no mp-nav row. B receipt (f29b51926) unchanged.

Open rows: only (1) "漫游护照与工具" hub sheet (A half, owner Q9, coordinator). **Half done.** Run stopped.

## Run 11-29 ~02:5x UTC (hourly, A lane) — combined-r7 d70797fe2 already merged

Fetched: `origin/ui/combined-r7` is still d70797fe2 (already in this branch), sweep index still build d70797fe2 (mp-nav sheets read clean last run), brief unchanged after the 01:30 sweep (no mp-nav finding). No `cursor-k60-a*` receipt on any branch; `cursor-k50-p01…p03` carry no mp-nav row. B receipt (5ccb03d58): run line only, no new rows. No code change, so the gates' last result stands (a11y 0 new, ratchet 46/46 new 0, design PASS).

Open rows: only (1) "漫游护照与工具" hub sheet (A half, owner Q9, coordinator). **Half done.** Run stopped.

## Run 11-29 ~03:2x UTC (half-hourly, A lane) — merged combined-r7 678996ef1

Fetched; checked out `origin/mp/r3-nav` 428069ab0 and merged `origin/ui/combined-r7` 678996ef1 (clean). Brief re-read through the 02:15 sweep and the 02:15 owner note: no coordinator finding for mp-nav (02:15 rows are mp-journey / mp-mine). Contract cleanup `/api/compliance/usage-records` stays closed. No `mp/r3-k60-states` branch yet, so no `→ mp-nav` rows to pick up. Sweep index still build d70797fe2 (mp-nav sheets read clean earlier). B receipt: run line only, B half empty.

Open rows: only (1) "漫游护照与工具" hub sheet (A half, owner Q9, coordinator). **Half done.** Run stopped.

## Run 11-29 ~04:xx UTC (hourly, A lane) — merged combined-r7 5069e6a27

Fetched; checked out `origin/mp/r3-nav` e99a08d8a and merged `origin/ui/combined-r7` 5069e6a27 (clean). Gates: scaffold ok, a11y 0 new, ratchet 46 / baseline 46 / new 0, design consistency PASS. Brief re-read through the 02:15 owner note: no new coordinator finding for mp-nav. Sweep index still build d70797fe2 (mp-nav sheets read clean earlier). New: `mp/r3-k60-states` exists and hands one row to this area (matrix row 21):

| A-receipt row | MP → native | gap | status |
|---|---|---|---|
| (2) k60-states row 21 → nav: 消息 Messages loading (P42) | MP `subpackageB/pages/im/list` → App/MessagingComponents.swift:277 `MessagingReadScreen` | first load is a centred `ProgressView { messaging.loading }`; P42 asks for the redacted row skeleton → `CYSkeleton(variant: .row, label: "messaging.loading")`, identifier `.loading` kept (k60 recipe) | Not done — B half (see split) |

Open rows in file order: (1) "漫游护照与工具" hub sheet (owner Q9, coordinator) | (2) k60 row 21 Messages skeleton. Split at the middle: A = (1), B = (2). A half is owner-blocked. **Half done.** Run stopped.

## Run 11-29 ~04:xx UTC (half-hourly, A lane) — merged combined-r7 180f01696
Fetched; checked out `origin/mp/r3-nav` e40d3afe1 and merged `origin/ui/combined-r7` 180f01696 (clean). Brief re-read through the 03:10 Core-test note and the 03:12 sweep: no coordinator finding for mp-nav. Contract cleanup `/api/compliance/usage-records` stays closed. Sweep index still build 8b103a0d8 (mp-nav sheets read clean earlier). `k60-states-r3.md` still has only row 21 `→ nav` (Messages skeleton, `MessagingComponents.swift:277` still a `ProgressView`), which is the B half per the last split. B receipt: no new rows. Gates: scaffold ok, a11y 0 new, ratchet 46 / baseline 46 / new 0, design consistency PASS.

Open rows in file order: (1) "漫游护照与工具" hub sheet (owner Q9, coordinator) | (2) k60 row 21 Messages skeleton (B half). A half is owner-blocked. **Half done.** Run stopped.

## Run 11-29 ~06:xx UTC (hourly, A lane) — merged combined-r7
Fetched; checked out `origin/mp/r3-nav` a4c36e34e and merged `origin/ui/combined-r7` (clean). Brief re-read through the OWNER GOAL 03:45 section: no coordinator finding for mp-nav (03:12 sweep: no regressions; index still build 8b103a0d8, mp-nav sheets clean). Row (2) k60 row 21 Messages skeleton: **done (B lane)**, `mp-nav-b` f1bd2817f. `k60-states-r3.md` has a new `→ nav` row 53 (chat first page), not yet in either receipt, so the A lane took it this run and finished it (B never saw it open).

| Row | MP → native | before | after | status |
|---|---|---|---|---|
| (3) k60-states row 53 → nav: 聊天 chat first-page loading (P42) | MP `subpackageB/pages/im/chat` → App/MessagingHistoryView.swift `ChatHistoryLoading` (`fills: true`, call sites :166, :183) | first page showed a centred `ProgressView(messaging.loading)` | `CYSkeleton(variant: .row, label: labelKey)` with `.padding()` and top alignment (same recipe as row 21), identifier `messaging.history.loading` kept, VoiceOver still reads the loading words; load-earlier (`fills: false`, :321) keeps the inline spinner as k60 asks. Level B | done → fixed |

Open rows in file order: only (1) "漫游护照与工具" hub sheet (owner Q9, coordinator). **Half done.** Run stopped.

## Run 11-29 ~07:xx UTC (half-hourly, A lane) — merged combined-r7 052f5c7b9
Fetched; checked out `origin/mp/r3-nav` 0aca0922a and merged `origin/ui/combined-r7` 052f5c7b9 (clean). Brief re-read through the OWNER GOAL 03:45 section: no new coordinator finding for mp-nav (sweep index still build 8b103a0d8, mp-nav sheets clean). Contract cleanup `/api/compliance/usage-records` stays repointed here; the PrivacyProtectionPageModel route-grant question in `docs/release/core-test-failures-1129.md` belongs to core-green, not this lane. `InboundLinkCatalogTests` roam share-link failure was fixed by the coordinator (04:27). Chat-info `read_to` (00:30 row) still in place (`Core/IMExpandedService.swift:64`). `k60-states-r3.md` `→ nav` rows 21 (B) and 53 (A) are both done; no new ones. B receipt: no new rows. Gates: scaffold ok, a11y 0 new, ratchet 46 / baseline 46 / new 0, design consistency PASS.

Open rows in file order: only (1) "漫游护照与工具" hub sheet (owner Q9, coordinator). **Half done.** Run stopped.

## Run 11-29 ~09:xx UTC (hourly, A lane) — merged combined-r7
Fetched; checked out `origin/mp/r3-nav` f1b469322 and merged `origin/ui/combined-r7` (one docs conflict in `docs/release/core-test-failures-1129.md`, kept both sides). Brief re-read through the 04:50 merge notes: no new coordinator finding for mp-nav (sweep index still build 8b103a0d8, mp-nav sheets clean). `k60-states-r3.md` `→ nav` rows 21 and 53 are done; no new ones. The merge adds `RouteUnavailableState` (k60-states F7, Back on a bad deep link): checked, no nav change needed. B receipt: nothing new in progress. Gates: scaffold ok, a11y 0 new, ratchet 46 / baseline 46 / new 0, design consistency PASS.

Open rows in file order: only (1) "漫游护照与工具" hub sheet (owner Q9, coordinator). **Half done.** Run stopped.

## Run 11-29 ~10:xx UTC (hourly, A lane) — combined-r7 452279df3 already merged
Fetched; `origin/mp/r3-nav` 937acac21 already contains `origin/ui/combined-r7` 452279df3. Brief re-read through the 04:50 merge notes: no new coordinator finding for mp-nav (sweep index still build 8b103a0d8, mp-nav sheets clean). `k60-states-r3.md` (da287f72f) has a new `→ nav` row 137, in neither receipt, so the A lane took it (B half empty).

| Row | MP → native | before | after | status |
|---|---|---|---|---|
| (4) k60-states row 137 → nav: 通知送达记录 delivery log loading (P42) | notification destinations → App/NativeNotificationDeliveryLogView.swift (:53, :63, :66) | first page and the pre-reader states showed a centred `ProgressView` / `CYLoadingState` | `CYSkeleton(variant: .row, label: "cy.state.loading")` with `.listRowBackground(Color.clear)` while no page is loaded; a reread with rows on screen keeps the inline spinner (k60 recipe: in-place refresh). Level C | done → fixed |

Open rows in file order: only (1) "漫游护照与工具" hub sheet (owner Q9, coordinator). **Half done.** Run stopped.

## Run 11-29 ~06:3x UTC (half-hourly, A lane) — combined-r7 452279df3 already merged
Fetched; `origin/mp/r3-nav` a80e4487a already contains `origin/ui/combined-r7` 452279df3. Brief unchanged since the 04:50 merge notes: no new coordinator finding for mp-nav (sweep index still build 8b103a0d8, mp-nav sheets clean). `k60-states-r3.md` (da287f72f) `→ nav` rows 21, 53, 137 are all done; no new ones. B receipt (3f94f3564): B half empty. Next page in the area without a row: ran the k60 F10 `page spinner` gate (from `origin/mp/r3-k60-states`, not yet merged) over the nav files.

| Row | MP → native | before | after | status |
|---|---|---|---|---|
| (5) Messages 合作邀请 strip first load (P42, F10 gate hit) | MP `subpackageB/pages/im/list` (wxml:106 coop invites) → App/IMCoopInviteStripView.swift `content` `.loading` | labelled `ProgressView` 正在加载合作邀请 | `CYSkeleton(variant: .row, label:)` with the same words for VoiceOver, identifier `im.coopStrip.loading` kept. Level B | done → fixed |

Other F10 hits checked and left: `NativeNotificationDeliveryLogView.swift:58` is the in-place reread spinner (k60 recipe keeps it); `IMVoiceViews.swift:271` is voice-playback loading (busy, P10). Channel/club spinners belong to mp-club.

Open rows in file order: only (1) "漫游护照与工具" hub sheet (owner Q9, coordinator). **Half done.** Run stopped.

## Run 11-29 ~12:xx UTC (hourly, A lane) — combined-r7 452279df3 already merged
Fetched; `origin/mp/r3-nav` a9a3cbaca already contains `origin/ui/combined-r7` 452279df3 (no new combined commit). Brief unchanged since the 04:50 merge notes: no new coordinator finding for mp-nav (sweep index still build 8b103a0d8, mp-nav sheets clean). `k60-states-r3.md` `→ nav` rows 21, 53, 137 all done; no new ones. B receipt: B half empty. Re-ran the k60 F10 `page spinner` gate (from `origin/mp/r3-k60-states`) filtered to nav files: no nav-owned hit left. `NativeChannelNotificationConversationView.swift:25` is channel notification *settings* (reached from channel context, not a notification tap destination) → mp-club; `RoamMapHomeRoutes` / `OfficialRouteViews` → mp-roam; `SearchRoutePreviewView` → mp-home; `IMVoiceViews.swift:271` stays (voice playback busy, P10).

For other lanes: mp-club — `App/NativeChannelNotificationConversationView.swift:25` preference first load is a centred `ProgressView` inside the Form; P42 recipe `CYSkeleton(variant: .row, label:)` + `.listRowBackground(Color.clear)`.

Open rows in file order: only (1) "漫游护照与工具" hub sheet (owner Q9, coordinator). **Half done.** Run stopped.

## Run 11-29 ~12:3x UTC (half-hourly, A lane) — combined-r7 452279df3 already merged
Fetched; `origin/mp/r3-nav` c8df9f6f3 already contains `origin/ui/combined-r7` (no new combined commit). Brief unchanged since the 04:50 merge notes: no new coordinator finding for mp-nav (sweep index still build 8b103a0d8, mp-nav sheets clean); contract cleanup `/api/compliance/usage-records` stays closed (H-16). `k60-states` `→ nav` rows 21, 53, 137 all done. B half empty. Next page in the area without a row: notification destinations, local City notifications' actions (OWNER GOAL P0, "a button that does nothing").

| Row | MP → native | before | after | status |
|---|---|---|---|---|
| (6) City 保护还剩 1 小时 notification, action 开护盾 · 60 积分 and plain tap; 保护结束了 reminder; 被拿走 notice | notification destinations → App/MPParityDeepLinkEntry.swift `MPNotificationTapRouter.didReceive`, App/CityKit/CityNotifications.swift, CityTerritoryNoticeCard.swift `CityDeepLinks`, CityRoamRootView.swift `openDeepLink` | the 开护盾 action (`.foreground`) and a plain tap both only switched to 漫游 (`page = pages/roam/index`): the action shielded nothing and the player had to find the place again; the `territoryId` in userInfo was never read, and the 保护结束了 / 被拿走 notices carried none | the router reads `territoryId` (`CityNotifications.territoryKey`) and hands it to `CityDeepLinks.openProperty(_:shield:)` before routing the page: a tap opens that place's property sheet on the City board (same path as the cityTerritory IM card), 开护盾 opens its shield step (`CitySheetRoute.shield`, where the player confirms the 60 积分 — nothing is charged from the notification). 保护结束了 and 被拿走 now carry the territory too. 稍后 still opens nothing. Level C | done → fixed |

Gates: scaffold ok, a11y 0 new, ratchet 46 / baseline 46 / new 0, design consistency PASS. Not compiled here. Open rows in file order: only (1) "漫游护照与工具" hub sheet (owner Q9, coordinator). **Half done.**

## Run 11-29 ~13:3x UTC (hourly, A lane) — combined-r7 already merged
Fetched; `origin/mp/r3-nav` 0f67fe38e already contains `origin/ui/combined-r7` (merge: up to date). Brief unchanged since the 04:50 merge notes: no new coordinator finding for mp-nav (sweep index still build 8b103a0d8). `k60-states` `→ nav` rows 21, 53, 137 all done; B half empty. Re-scan of notification destinations: local window reminders (`AppleLocalReminderProvider.topicPage`), widget / Live Activity links (`QuestWidgetLinks`, `QuestWidgetBoard`: every `chein://mp/…` page resolves in `MiniProgramPageLink` / `MPReviewedPageScreen`), merchant page links (`PlayerLaunch.gate` in `AppSession.receiveNativeIntent`) are all fine. One gap left from row (6):

| Row | MP → native | before | after | status |
|---|---|---|---|---|
| (7) City protection notice arriving **while the app is open** (island instead of the banner) | notification destinations → App/MPParityDeepLinkEntry.swift `userNotificationCenter(_:willPresent:)`, new `MPNotificationTapRouter.openTapped(_:territoryId:)` | the island's 打开 / tap only routed `page` (= 漫游); the `territoryId` was dropped, so the player landed on the map and had to find the place again (row (6) fixed this only for the system banner tap) | `willPresent` reads `CityNotifications.territoryKey` and the island tap calls `openTapped`, which hands it to `CityDeepLinks.openProperty(_, shield: false)` before routing: the island opens that place's property sheet, same as a banner tap. Nothing is charged; the shield step still needs the banner's 开护盾 action + confirm. Level C | done → fixed |

Gates: scaffold ok, a11y 0 new, ratchet 46 / baseline 46 / new 0, design consistency PASS. Not compiled here. Open rows in file order: only (1) "漫游护照与工具" hub sheet (owner Q9, coordinator). **Half done.**

## Run 11-29 ~14:xx UTC (half-hourly, A lane) — combined-r7 452279df3 already merged
Fetched; `origin/mp/r3-nav` 69299fe36 already contains `origin/ui/combined-r7` 452279df3. Brief unchanged since the 04:50 merge notes: no new coordinator finding for mp-nav (sweep index still build 8b103a0d8, mp-nav sheets clean); `/api/compliance/usage-records` stays closed. `k60-states-r3.md` (e35082d6f) has two new `→ nav` rows, 190 (`IMVoiceViews`: F11 ×4 dead `*.unavailable` states) and 191 (`IMCoopInviteStripView`: spinner already fixed as row (5); its ⚠ is inline `copy(zh, en)` strings, en/i18n). Split: A = 190, B = 191.

| Row | MP → native | before | after | status |
|---|---|---|---|---|
| (8) k60-states row 190 → nav: 私信语音 compose / playback dead ends (F11, OWNER GOAL P0 "dead end") | MP `subpackageB/pages/im/chat` (voice message) → App/IMVoiceViews.swift `IMVoiceComposeView`, `IMVoicePlaybackView` | four bare `ContentUnavailableView`s with no action: compose `d7.imCompose.unavailable` (whole page, inside a Form row), mic `d7.imVoice.unavailable` and `.closed` `d7.imCompose.unavailable` (inline), playback `d7.imVoice.messageUnavailable` (whole page, inside a Form row) | whole-page cases → `RouteUnavailableState(identifier:title:)` with the page's own words and 返回 / Back, replacing the Form (ids `im.voice.compose.unavailable`, `im.voice.playback.unavailable`); inline cases → `ContentUnavailableView` with a 关闭 / Close `CYStateActionButton(style: .secondary)` (kit large size; `closedState`). Playback modifiers moved to the outer `Group` so both branches keep title / privacy / stop-on-leave. `App/MemberMissingLinkState.swift` taken verbatim from `origin/mp/r3-k60-states` (F11 `title:`), so the merge is clean. Level A | done → fixed |

## Run 11-29 ~16:xx UTC (hourly, A lane) — combined-r7 452279df3 already merged
Fetched; `origin/mp/r3-nav` b8603ff04 already contains `origin/ui/combined-r7` (merge: up to date). Brief unchanged since the 04:50 merge notes: no new coordinator finding for mp-nav (sweep index still build 8b103a0d8). `k60-states-r3.md` (2996c619e) `→ nav` rows 21, 53, 137, 190, 191 all done (191 by B); no new ones. B receipt: half done. Re-checked every MP `onShareAppMessage` path against `docs/release/aasa.json`: all covered (the `/pages/search2/result` and `/pages/activity/detail/detail` hits are in `scripts/shot-matrix.js` / tests, not shares). Next edge without a row: the `chein://ticket/<id>` deep link (OWNER GOAL P0 "wrong destination").

| Row | MP → native | before | after | status |
|---|---|---|---|---|
| (9) `chein://ticket/<id>` (event-countdown widget `QuestWidgetBoard.ticket(_:)`, wallet id from `HomeTodayCandidate` "ticket-<id>") | MP 票夹 `subpackageMember/signup/index` 入场码 → App/QuestifyApp.swift `replayDeepLink`, App/PassportView.swift, App/AccountView.swift, App/TicketPassSheet.swift `current(in:)` | the link's id was dropped (`case .ticket:`): the pass sheet always led with `CYPassCardPick` (first ready ticket), so a widget for the 2nd upcoming event opened the wrong 入场码 | the root keeps `deepLinkTicketID` and passes it as `ticketPassFocusID` (Passport → Account); Account sets `ticketPassFocus` when the link opens the sheet and clears it on dismiss (a manual open still leads with the default pick). `TicketPassSheet.focusTicketID` is used after the player's own swipe choice and before the default pick; an id not in the wallet falls back to the default. Gating unchanged (wallet reader, sign-in). Test `Tests/ContractChecks/test_ticket_link_focus_wiring.py` (4). Level B | done → fixed |

Gates: scaffold ok, a11y 0 new, ratchet 46 / baseline 46 / new 0, design consistency PASS; `test_ticket_link_focus_wiring` 4 OK + `test_native_repair_batch_integration` OK. Not compiled here. Open rows in file order: only (1) "漫游护照与工具" hub sheet (owner Q9, coordinator). **Half done.**

## Run 11-29 ~17:xx UTC (half-hourly, A lane) — combined-r7 452279df3 already merged
Fetched; `origin/mp/r3-nav` 82f55ed27 already contains `origin/ui/combined-r7` 452279df3. Brief unchanged since the 04:50 merge notes: no new coordinator finding for mp-nav (sweep index still build 8b103a0d8, mp-nav sheets clean). `k60-states-r3.md` (2996c619e) `→ nav` rows 21, 53, 137, 190, 191 all done; no new ones. `mp-nav-b` (565750e4c): no open row.

| Row | MP → native | check | result | status |
|---|---|---|---|---|
| (10) k60-states row 190, remaining "✗ spin `:271`" cell (now `App/IMVoiceViews.swift:301`, plus `:92` / `:136` / `:155`) | MP `subpackageB/pages/im/chat` voice message → `IMVoicePlaybackView`, `IMVoiceComposeView` | each spinner shows only after the player taps 播放 / 上传 / 发送 (buffering, upload, check, send), next to the control; none is a first content load | P42 (skeleton) covers first content loads; action progress stays a labelled `ProgressView` (P10). No change | done (no change) |
| (11) MP navigation-edge sweep: every `wx.navigateTo / redirectTo / reLaunch / switchTab` `url:` in `origin/mp-source:chengyinhub-xcx/**/*.js` (116 distinct non-merchant page paths) | MP → `Core/MiniProgramPageLink.swift` page rules, `App/MPParityKit.swift` routes | each path must be a page the native router knows | 111 / 116 known. The 5 unknown are not live pages: `pages/club/dissolution(-blockers)` (deleted 09-06, only in MP unit tests), `pages/publish/images/mer1` (an image path), `pages/unknown/index`, `pages/x(/index)` (test fixtures). Tab roots match `app.json` tabBar (5/5, `HomeLanding.tabRoots`). Content universal links `/app/<activity|club|topic|template|post>/<id>` and `poi` / `roamSession` all resolve to reviewed pages. Coop island route `IslandRoutes.coopInvite` is reachable only with `merchantCenterEnabled` (strip factory gate), so Release has no dead coop tap | done (no gap) |

Gates: docs only (no Swift change). Open rows in file order: only (1) "漫游护照与工具" hub sheet (owner Q9, coordinator). **Half done.**

## Run 11-29 ~18:xx UTC (hourly, A lane) — combined-r7 452279df3 already merged
Fetched; `origin/mp/r3-nav` 6dd9ba656 already contains `origin/ui/combined-r7` 452279df3 (merge: up to date). Brief unchanged since the 04:50 merge notes: no new coordinator finding for mp-nav (sweep index still build 8b103a0d8, mp-nav sheets clean). `k60-states-r3.md` (04d24f0fd) `→ nav` rows 21, 53, 137, 190, 191 all done; no new ones. `mp-nav-b` (d14397af3): B half empty. Re-checked notification destinations: every local notification the app schedules (`CityNotifications` ×4, `AppleLocalReminderProvider.replace`) carries the `page` key that `MPNotificationTapRouter.routeKeys` reads, and City notices also carry `territoryKey` (rows 6–7); no payload routes nowhere. No change.

Open rows in file order: only (1) "漫游护照与工具" hub sheet (owner Q9, coordinator). **Half done.**

## Run 11-29 ~18:3x UTC (half-hourly, A lane) — combined-r7 452279df3 already merged
Fetched; `origin/mp/r3-nav` 352e69561 already contains `origin/ui/combined-r7` 452279df3. Brief unchanged since the 04:50 merge notes (no new coordinator finding for mp-nav; sweep index still build 8b103a0d8). `k60-states-r3.md` (04d24f0fd) `→ nav` rows 21, 53, 137, 190, 191 all done; no new ones. `mp-nav-b` (d14397af3): B half empty. Re-scan of the remaining entry edges: every `chein://` URL the app or widget emits (`roam/go`, `ticket/<id>`, `club/<id>/join`, `referral|gift|seat/<token>`, `landing`, `mp/<page>` ×10) parses in `Core/CheinDeepLink.swift:58-76` / `MiniProgramPageLink` (`club/<id>/leave` and `nope` are negative test probes only); App Shortcuts phrases (6) all have en + zh-Hans in `Resources/AppShortcuts.xcstrings`; the only notification category (City shield, `CityNotifications.swift:29-32`) routes per rows 6–7. No change.

Open rows in file order: only (1) "漫游护照与工具" hub sheet (owner Q9, coordinator). **Half done.**

## Run 11-29 ~20:xx UTC (hourly, A lane) — merged combined-r7 0b449b080
Fetched; merged `origin/ui/combined-r7` 0b449b080 into `origin/mp/r3-nav` ef1150a68 (clean). Brief re-read through the 04:50 merge notes: no new coordinator finding for mp-nav (sweep index still build 8b103a0d8). `k60-states-r3.md` (9e474445b) `→ nav` rows 21, 53, 137, 190, 191 all done; no new ones. `mp-nav-b`: B half empty. Next edge without a row: in-app share links that still send bare text (re-scan of every `ShareLink(item:)` outside `PublicContentShareLink`).

| Row | MP → native | before | after | status |
|---|---|---|---|---|
| (12) 邀请同行加入 share on the play circle card | MP `pages/play/circle/index.js:500-505` `onShareAppMessage` (path `?topicId=&themeCode=&inviteCode=`; the circle page forwards to `pages/play/index?topicId=&inviteCode=`, index.js:72-78, which consumes the code, play/index.js:742) → App/PlayPlayerAndCircleViews.swift `PlayCircleView.hero`, Core/PublicContentShareLink.swift `playInvite(topicID:inviteCode:)` | the share sent only the bare invite code: the receiver had to find the walk and type the code (dead-ish end) | the share is `https://www.chengyinhub.com/pages/play/index?topicId=<id>&inviteCode=<code>` (built only when `PlayCircleLegacyLink` keeps the code unchanged and `UniversalLinkParser` reads the same page back), with the message "Join my walk on Chein. Invite code: %@" / "一起加入我的城瘾同行，邀请码：%@" (new key `playx.circle.shareMessage %@`); a code that would not survive the link falls back to the code text. The native receiver already routes play links with `inviteCode` (`MPReviewedPageScreen` `pages/play/index`). AASA (`aasa.json` + template) claims `/pages/play/index`; the circle path itself stays unclaimed (old MP cards carry `themeCode`, which the native rule rejects, so they keep opening the web page). Test `PublicContentShareLinkTests.testCircleInviteShareIsThePlayLinkWithTheCodeThatParsesBack`. Other bare-text shares checked: `ClubCommunityViews:833` / `ClubWorkbenchKit:245` `link.path` are unreachable fallbacks (`ClubShareURL.url` always returns the https or `chein://mp` link). Level B | done → fixed (not compiled here) |

Gates: scaffold ok, a11y 0 new, ratchet 46 / baseline 46 / new 0, design consistency PASS, missing string keys 0, en strings blocking 0.

Open rows in file order: only (1) "漫游护照与工具" hub sheet (owner Q9, coordinator). **Half done.**

## Run 11-29 ~21:xx UTC (half-hourly, A lane) — combined-r7 0b449b080 already in
Fetched; `origin/mp/r3-nav` 757d6649e already holds `origin/ui/combined-r7` 0b449b080 (same content, rebased hashes). Brief unchanged since the 04:50 merge notes: no new coordinator finding for mp-nav (sweep index still build 8b103a0d8). `k60-states-r3.md` (9e474445b) `→ nav` rows 21, 53, 137, 190, 191 all done; no new ones. `mp-nav-b` (3443b9d6a): B half empty. Next edge without a row: MP `onShareAppMessage` pages (30 non-merchant) whose native page offers no share.

| Row | MP → native | before | after | status |
|---|---|---|---|---|
| (13) 分享 on another player's page | MP `pages/userinfo/userinfo.js:70-77` → `subpackageMember/components/cy/profile/index.js:2408-2431` `getSharePayload` visitor branch (title 「<昵称> 的城市主页」, path `/pages/userinfo/userinfo?userId=<id>`) → App/SocialPublicProfileView.swift toolbar, Core/PublicContentShareLink.swift `playerProfile(memberID:)` | a visitor had no way to share the page (only the 举报/拉黑 menu); the own-profile identity card is text-only by design and stays so | toolbar `ShareLink` (square.and.arrow.up, "Share profile" / 分享主页) next to the safety menu, only for someone else's page, sending `https://www.chengyinhub.com/pages/userinfo/userinfo?userId=<id>` (kept only when `UniversalLinkParser` reads the same page back; AASA already claims `/pages/userinfo/userinfo`), subject/message 「%@ 的城市主页」 / "%@'s city page" from the loaded nickname, fallback 「城瘾 · 城市探索」 / "Chein · City exploring". New keys `social.profile.share`, `social.profile.shareTitle %@`, `social.profile.shareFallbackTitle`. Test `testPlayerProfileShareIsTheMiniProgramUserInfoLinkThatParsesBack`. Other MP share pages checked: activity / official / club / square / team / template / topic / information / play circle / official route / POI / journey settle+report (topic) already share; `myinvite` + profile invite card (`?inviter=`) is `SocialInviteHistoryView` (FIN-20-6); `talent/list` shares per card (club post / topic links exist); `roam/session` footprint share is mp-roam's card. Level B | done → fixed (not compiled here) |

Gates: scaffold ok, a11y 0 new, ratchet 46 / baseline 46 / new 0 (social key-count pin 127 → 130 with the MP source note), design consistency PASS.

Open rows in file order: only (1) "漫游护照与工具" hub sheet (owner Q9, coordinator). **Half done.**

## Run 11-29 ~22:xx UTC (hourly, A lane) — merged combined-r7 (xcstrings: both sides' keys kept)
Fetched; merged `origin/ui/combined-r7` (conflicts: `core-test-failures-1129.md` → theirs; `Localizable.xcstrings` → key union, our 4 `social.profile.share*` keys added). Brief unchanged since the 04:50 merge notes: no new coordinator finding for mp-nav (sweep index still build 8b103a0d8). `k60-states-r3.md` `→ nav` rows 21, 53, 137, 190, 191 all done; no new ones. `mp-nav-b` receipt: B half done. Next edge without a K50 row: the launch consent gate (MP `pages/privacy`, the first navigation edge of a fresh install).

| Row | MP → native | before | after | status |
|---|---|---|---|---|
| (14) K50 `pages/privacy` (spec `docs/mp-pages/pages/privacy/index.md`), pending-authorization state = launch consent gate | MP privacy/index.wxml:3-22 → App/UsageConsentGateView.swift `UsageConsentGateView` (shown by `usageConsentLaunchGate`, QuestifyApp.swift:935, and `UsageConsentSignInRequirement`) | Sections in MP order present: title 隐私保护 (inline) ✓, lead 我们只在你使用相关功能时处理必要信息。 ✓, 我已阅读并同意 + 《用户服务协议》《隐私保护指引》 ✓ (document rows open as sheets, checkbox → `Toggle`), no close while pending (`interactiveDismissDisabled`) ✓, 同意并继续 disabled until checked ✓, 暂不同意 → guest browsing (MP `disagreePrivacy` → back to 首页) ✓. Gap: the actions were stacked with 暂不同意 as a small borderless text line under the button; the MP (owner decision 2026-08-06, wxml:17-21) puts the two buttons side by side, 暂不同意 (secondary) left, 同意并继续 right | `ViewThatFits`: one row [暂不同意 `.bordered`][同意并继续 `.borderedProminent`], equal width, `.large` control size, labels one line with `fixedSize` so English never truncates; when the row does not fit (large Dynamic Type / AX) the two stack full width with agree first. Identifiers, haptic and disabled rule unchanged (`EntryUsageConsentFlowTests` ids kept). The settings state (位置 / 待审媒体 rows) is the privacy page under 设置, not a navigation edge (mp-mine / settings). MP `submitError` inline error: native agreement is a local write (`try? policy.agree`), no network save, so no retry state is needed. Level C | done → fixed (not compiled here) |
Gates: scaffold ok, a11y 0 new, ratchet 46 / baseline 46 / new 0, design consistency PASS. Not compiled here. Open rows in file order: only (1) "漫游护照与工具" hub sheet (owner Q9, coordinator). **Half done.**

## Run 11-29 ~23:xx UTC (hourly, A lane) — merged combined-r7 (xcstrings conflict → combined's file, it already holds our keys)
Fetched; merged `origin/ui/combined-r7` into `origin/mp/r3-nav` 87596ec1f (one conflict, `Resources/Localizable.xcstrings`: combined already carries every key of ours, so its file was taken). Brief re-read through the 04:50 merge notes: no new coordinator finding for mp-nav (sweep index still build 8b103a0d8, mp-nav sheets clean). `k60-states-r3.md` `→ nav` rows 21, 53, 137, 190, 191 all done; no new ones. `mp-nav-b`: B half done. Re-scan of the tab-root link edges in `MPReviewedPageScreen` (MP `switchTab` pages): 首页 / 漫游 / 我的 hand off to their tab, 发布 did not.

| Row | MP → native | before | after | status |
|---|---|---|---|---|
| (15) Link to the 发布 tab root (MP `switchTab` → `pages/template/index`, app.json tabBar 3) when it reaches the reviewed-page screen instead of `HomeLanding.tabRoots` (an in-page MP link, the entry sheet) | App/MPReviewedPageScreen.swift `screenBand0` | pushed `DiscoveryTemplateBrowserView`, the older template browser, as a second 发布 page with its own chrome; the 发布 tab root is now `PublishTabRootView` (shelf + “+” menu), so the link opened a different page from the tab (OWNER RULE 2: one navigation pattern) | `case "pages/template/index" where rootTabSwitch.isAvailable` → `MPTabHandoff { dismissNativeEntry(); rootTabSwitch(.publish) }`, same as 首页 / 漫游 / 我的; a host without the tab switch keeps the browser. `templatedetail2` (not in MP app.json) unchanged. Test `Tests/ContractChecks/test_publish_tab_link_handoff.py` (3). Level C | done → fixed (not compiled here) |
Gates: scaffold ok, a11y 0 new, ratchet 46 / baseline 46 / new 0, design consistency PASS; `test_publish_tab_link_handoff` 3 OK. Not compiled here. Open rows in file order: only (1) "漫游护照与工具" hub sheet (owner Q9, coordinator). **Half done.**
## Run 11-29 ~23:xx UTC (half-hourly, A lane) — `origin/mp/r3-nav` 87596ec1f
Fetched; branch at `origin/mp/r3-nav` 87596ec1f (holds combined-r7). Brief re-read through the 12:40 Core-test note: no new coordinator finding for mp-nav (sweep index still build 8b103a0d8). Contract cleanup `/api/compliance/usage-records` and `readCursor` stay closed. `k60-states-r3.md` `→ nav` rows 21, 53, 137, 190, 191 all done; no new ones. Re-checked every MP `onShareAppMessage` path against `docs/release/aasa.json`: the only player-facing shares still unclaimed were the `/pages/index/index` invite / QR forms.

| Row | MP → native | before | after | status |
|---|---|---|---|---|
| (16) MP invite card + home QR universal links | MP `subpackageMember/components/cy/profile/index.js:2413`, `subpackageMember/myinvite/myinvite.js:25` (`/pages/index/index?inviter=<uid>`), home QR `?scene=` → app's own share `MemberInviteShareLink` (Core/ClubShareLink.swift:88, App/SocialInviteHistoryView.swift), reader `NativeNavigationContract.homeReferral` (Home tab + inviter queued) | the parser reads these links (InboundLinkCatalogPages `pages/index/index?inviter=7` → Home tab, `?scene=tp.7` → topic …), but `aasa.json` / `aasa-template.json` did not claim `/pages/index/index` at all (11-28 08:xx row left tab roots out), so a friend with the app installed opening the app's own invite link landed in Safari and the inviter never reached `DoorReferralQueue` | two query-scoped AASA components: `/pages/index/index` with `?inviter=?*` and with `?scene=?*` (both files, same position after the team-join rows). The bare `/pages/index/index` stays unclaimed, so the 08:xx "site home" decision holds. Older `?id=` cards keep the web page. Test `Tests/ContractChecks/test_mp_nav_aasa_home_referral.py` (2). Level B | done → fixed |

Gates: scaffold ok, a11y 0 new, ratchet 46 / baseline 46 / new 0, design consistency PASS; new test 2 OK. Open rows in file order: only (1) "漫游护照与工具" hub sheet (owner Q9, coordinator). **Half done.**

## Run 11-29 ~23:5x UTC (hourly, A lane) — merged combined-r7 (clean)
Fetched; merged `origin/ui/combined-r7` into `origin/mp/r3-nav` 6cfb65f3d (clean). Brief re-read through the 12:40 Core-test note: no new coordinator finding for mp-nav (sweep index still build 8b103a0d8). `k60-states-r3.md` (`origin/mp/r3-k60-states`, 13:01Z) has a **new `→ nav` row 358** (Settings › notifications foreground unread), in neither receipt; `mp-nav-b` last run says "no new ones", so the A lane took it (same precedent as row 53).

| Row | MP → native | before | after | status |
|---|---|---|---|---|
| (17) k60-states row 358 → nav: 前台未读 Foreground unread (Settings › notifications) | MP `subpackageB/pages/im/list` unread counts → App/NativeChannelForegroundUnreadEntry.swift `NativeChannelUnreadSummaryContent` (shown in `NativeChannelNotificationGlobalView` and `NativeChannelNotificationConversationView` Forms) | first load was a centred `ProgressView { d7.channelUnread.loading }` inside the section (P42 asks for the skeleton); a failed read showed only the text 「未读读取失败」 with no way to retry except pull-to-refresh | loading → `CYSkeleton(variant: .row, label: "d7.channelUnread.loading")`; failed → `CYInlineError("d7.channelUnread.failed", retryTitle: "action.retry")` whose Retry runs the host's own refresh (Global / Conversation: `retryUnread(expected:)` = the pull-to-refresh `perform { $0.refresh() }` under the screen ticket, skipped while busy; the foreground entry: its `refresh()`). Counts, identifiers and the no-ACK / no-prompt rules unchanged. Note: `NativeChannelForegroundUnreadEntry` itself has no call site (only its summary content is used); left in place. Level C | done → fixed (not compiled here) |
Gates: scaffold ok, a11y 0 new, ratchet 46 / baseline 46 / new 0, design consistency PASS. Not compiled here. Open rows in file order: only (1) "漫游护照与工具" hub sheet (owner Q9, coordinator). **Half done.**

## Run 11-29 ~13:3x UTC (half-hourly, A lane) — merged combined-r7 1821d32e7
Fetched; `origin/mp/r3-nav` 91e421656 merged with `origin/ui/combined-r7` 1821d32e7 (conflicts only in other lanes' files: `ClubComponents.swift`, `ClubDirectoryView.swift` and 7 lane receipts → combined's version; nav files clean). Brief re-read through the 12:40 Core-test note: no new coordinator finding for mp-nav (sweep index still build 8b103a0d8). Contract cleanup `/api/compliance/usage-records` (H-16) and chat-info `read_to` stay closed. `k60-states-r3.md` `→ nav` rows 21, 53, 137, 190, 191, 358 all done; no new ones. `mp-nav-b`: B half empty. Next edge without a row: external call edges (MP `wx.makePhoneCall`).

| Row | MP → native | before | after | status |
|---|---|---|---|---|
| (18) MP `wx.makePhoneCall` edges with a typed number | MP `pages/activity/components/event-attendance/index.js:175` (拨打主办), `pages/club/event-ops` member-call (wxml:101-104), club roster call → App/PlayAreaPopupCloseSurfaces.swift `PlayAttendanceDialModal` onConfirm, App/ClubRosterBucketContent.swift, App/ClubOpsEventInlineRoster.swift | the MP hands the number as typed to `makePhoneCall`; native built `URL(string: "tel:" + phone)` from the raw text, which is nil for "021-6123 4567" / "138 0000 0000": the attendance 拨打 confirm then showed 「拨号未完成，请重试」 every time (OWNER GOAL P0, button that does nothing), and the roster call links silently disappeared | new `Core/PhoneDialLink.url(_:)`: trims, keeps ASCII digits and one leading "+", needs ≥ 3 digits (same rule as the play-tools contact sheet `dial`). The three raw sites use it; the sites that already validate an 11-digit mobile (`ClubPhoneCall`, `ClubTopicDetailRows`, circle offer) and emergency numbers stay as they are. Merchant `NearbyMerchantView` already filters. Test `Tests/ContractChecks/test_mp_nav_phone_dial_link.py` (2). Level B | done → fixed (not compiled here) |

Gates: scaffold ok, a11y 0 new, ratchet 46 / baseline 46 / new 0, design consistency PASS; new test 2 OK. Open rows in file order: only (1) "漫游护照与工具" hub sheet (owner Q9, coordinator). **Half done.**

## Run 11-29 ~14:xx UTC (hourly, A lane) — merged combined-r7 945e58742
Fetched; merged `origin/ui/combined-r7` 945e58742 into `origin/mp/r3-nav` 4f232e5c9 (conflicts only in other lanes' files: `ClubComponents.swift`, `ClubDirectoryView.swift` and 5 lane receipts → combined's version; nav files clean). Brief re-read through the 12:40 Core-test note: no new coordinator finding for mp-nav (sweep index still build 8b103a0d8). `k60-states-r3.md` `→ nav` rows 21, 53, 137, 190, 191, 358 all done; no new ones. `mp-nav-b` (c9bcbea1b): B half empty. Next external edge without a row (after `makePhoneCall`): MP `wx.openSetting` (permission denied → system settings). Player sites already offer 去设置 (roam POI, stamp camera, QR scan, play/game cameras, live roam, city orienteering, share savers, nearby); the 首页 city locate did not.

| Row | MP → native | before | after | status |
|---|---|---|---|---|
| (19) 首页 city tap → locate → 去设置 (MP `wx.openSetting`) | MP `pages/index/index.js:1437-1439` `onTapHomeCity` → `getHomeCityLocation({userInitiated:true})`; fail 1402 → `offerLocationSettings` (1459-1481: 需要定位权限 · 无法获取位置… · 去设置 / 暂不, once per page, then the `device` toast; granted on return → locate again) and `showHomeCityLocationError` (120-125, `utils/index/home-city-location.js` `device` / `empty` toasts) → App/SessionHomeFeedView.swift `relocateHomeCity`, new `HomeCityLocationSettingsPrompt` (App/HomeCityLocationConsentHost.swift) | `try? await capture()` swallowed every failure: with location denied the 使用当前位置 tap did nothing (OWNER GOAL P0, a control that does nothing), no way to Settings; a fix outside the supported cities was silent too | denied (`RoamActionFailure.locationDenied`) → system `.alert` 需要定位权限 / "Location access needed" with 去设置 (opens `UIApplication.openSettingsURLString`) and 暂不 (cancel), once per 首页 instance; afterwards and for any other failure the toast 获取位置失败，请检查手机定位是否开启; no supported city → 未识别到所在城市，可手动选择城市. Returning from Settings (`scenePhase` → active) with when-in-use/always granted runs one silent locate (MP re-runs without `userInitiated`). Cancellation stays silent; consent read / 同意 paths unchanged. Six new keys `homeCity.settings.*`, `homeCity.locate.*` (en + zh-Hans, MP 小程序 → 城瘾 / Chein). Test `Tests/ContractChecks/test_mp_nav_home_city_settings.py` (3). Level B | done → fixed (not compiled here) |

Gates: scaffold ok, a11y 0 new, ratchet 46 / baseline 46 / new 0, design consistency PASS; new test 3 OK. Not compiled here. Open rows in file order: only (1) "漫游护照与工具" hub sheet (owner Q9, coordinator). **Half done.**

## Run 11-29 ~14:3x UTC (half-hourly, A lane) — `origin/mp/r3-nav` 37d090085 (holds combined-r7 945e58742)
Fetched; branch at `origin/mp/r3-nav` (combined-r7 already in). Brief re-read through the 12:40 Core-test note: no new coordinator finding for mp-nav (sweep index still build 8b103a0d8). `k60-states-r3.md` `→ nav` rows 21, 53, 137, 190, 191, 358 all done; no new ones. `mp-nav-b`: B half empty. Re-scan of MP `redirectTo` / `reLaunch` entry edges: home `consumeDoorScene` (MP pages/index/index.js:353-410) — `tp.` / `ac.` / `sh.` / `tm.` / `th.` scenes already land (`NativeNavigationContract.homeScene`), the 32-hex venue door code did not.

| Row | MP → native | before | after | status |
|---|---|---|---|---|
| (20) 扫门口码 = 开始游玩 (venue door QR, universal link `/pages/index/index?scene=<32-hex>`, `chein://door?scene=`) | MP pages/index/index.js:376-410 `consumeDoorScene` → `POST /api/play/scan-entry {code}` (`write: true, loginReason: 'play'`) → `pathForScanEntry` (utils/game-door-entry.js:26: `action == 'play'` → pages/play/index?topicId&activityId, else topic detail); guest 401 → 登录后继续, then the request resends → App/AppSessionDoorEntry.swift `prepareDoorRuntime`, App/NativeEntryLandingView.swift `.door`, App/AppSession.swift `synchronizeAccountMarketingEntry` | the composition built `DoorReferralService(scanEnabled: false, …)` although `/api/play/scan-entry` is `liveInProduction` and in `playPaths`: every door code showed 这张码暂时打不开 + 首页 (OWNER GOAL P0: a QR that opens nothing). A guest's sign-in also closed the entry, so the code was lost | `scanEnabled: true` → `DoorScanResult.destination` opens `SessionPlayRuntimeView` (activity / self-play) or `SessionTopicDetailView`, as the MP. A guest with a door code gets `ContentUnavailableView` 「登录后继续，这张码会带你开始游玩。」 with 登录 (`.borderedProminent`, LoginView `.player`) + 首页 (`.bordered`); after sign-in the code reopens once for the new account (`holdGuestDoor` / `resendGuestDoor`, cleared by any `dismissNativeEntry`). New keys `door.signIn`, `door.signInDetail` (en + zh-Hans). Pins updated: `test_mine_p1_15_inviter_binding`, `test_account_marketing_entry_integration` (scan now on). Test `test_mp_nav_door_scan_entry` (4). Level B | fixed |
Gates: scaffold ok, a11y 0 new, ratchet 46 / baseline 46 / new 0, design consistency PASS; new test 4 OK. Not compiled here. Open rows in file order: only (1) "漫游护照与工具" hub sheet (owner Q9, coordinator). **Half done.**

## Run 11-29 ~15:xx UTC (hourly, A lane) — merged combined-r7 (clean)
Fetched; merged `origin/ui/combined-r7` into `origin/mp/r3-nav` 1ab0a1242 (clean). Brief re-read through the 12:40 Core-test note and the 15:00 raw-string note: no new coordinator finding for mp-nav (sweep index still build 8b103a0d8). `k60-states-r3.md` `→ nav` rows 21, 53, 137, 190, 191, 358 all done; no new ones. `mp-nav-b`: B half empty. Next external edge without a row (after `makePhoneCall`, `openSetting`, door scene): MP `wx.openLocation` (地图导航). Sites checked: topic (TopicXcxSections), activity detail meeting point (ActivityDetailView), order detail (ProfileOrdersView), POI challenge (ChallengePOIView), roam place card (P1-21 app choice, RoamMapHomePlaceCard) all open the system map with the backend's GCJ-02 point; profile merchant about is merchant (out). The attendance meeting row did not convert.

| Row | MP → native | before | after | status |
|---|---|---|---|---|
| (21) 集合点 → 导航 (attendance meeting point, MP `wx.openLocation`) | MP `pages/activity/components/event-attendance/index.js:16` (「集合点存的是 WGS84,wx.openLocation 要 GCJ-02」), `:156-160` `navigate()` → `gcj02()` then `openLocation({…, scale: 16})`; wxml:43 meeting row → App/PlayAreaPopupCloseSurfaces.swift `OfficialAttendanceSectionView.navigate()` | handed the raw WGS-84 `latitude/longitude` to `maps://?ll=`: in China the Apple Maps pin landed a few hundred metres from the real meeting point (OWNER GOAL P0: a wrong place on the one button that tells a player where to meet) | new `Core/OfficialAttendanceService.swift` `OfficialAttendanceDirections.coordinate/mapsURL`: converts once with the shared `RuntimeLocationProjection.gcj02MapCenter` (same formula and China bounding box as the MP; unchanged outside China), label = meeting name else address, `z=16` (MP scale). The view calls it; row still disabled without coordinates (MP `canNavigate`). Tests: `Tests/CoreTests/OfficialAttendanceDirectionsTests.swift` (4), `Tests/ContractChecks/test_mp_nav_attendance_directions.py` (3, re-derives the expected point with the MP formula). Level B | fixed |
Gates: scaffold ok, a11y 0 new, ratchet 46 / baseline 46 / new 0, design consistency PASS; new contract test 3 OK. Not compiled here. Open rows in file order: only (1) "漫游护照与工具" hub sheet (owner Q9, coordinator). **Half done.**

## Run 11-29 ~15:3x UTC (half-hourly, A lane) — merged combined-r7 80f23f52d (clean)
Fetched; branch at `origin/mp/r3-nav` 0e54e8225, merged `origin/ui/combined-r7` 80f23f52d (clean; K60 IM Core tests and the en legal drafts, none in the nav area). Brief re-read through the 15:00 raw-string note: no new coordinator finding for mp-nav (sweep index still build 8b103a0d8, mp-nav sheets clean). `k60-states-r3.md` `→ nav` rows 21, 53, 137, 190, 191, 358 all done; no new ones. `mp-nav-b`: B half empty. Re-scan: widget / Live Activity / App Intent targets (`QuestWidgetLinks`, `QuestWidgetBoard`, `QuestPlanLinks`, `QuestAppIntentRoute`) all name MP pages that exist and that `InboundLinkCatalogPages` maps to a screen; every MP `onShareAppMessage` path is in the catalog too. About-page source address: tried a `Link`, reverted — `test_settings_native.py` pins selectable text + copy only (no `Link(`), an earlier decision. Found: share links that come back with share-tracking query items open nothing.

| Row | MP → native | before | after | status |
|---|---|---|---|---|
| (22) shared link with WeChat / campaign tracking items (`?from=singlemessage&isappinstalled=0`, `from=groupmessage`, `from=timeline`, `utm_*`) | MP share paths (`onShareAppMessage`, e.g. `pages/topic/index/index?id=`) as universal links `https://www.chengyinhub.com/…` and `/app/…` → Core/AppUniversalLinkRouter.swift `route(_:)` | every page rule rejects an unknown key (`MiniProgramPageLink`, `NativeEntryLinkPolicy`) and `/app/<kind>/<id>` needs no query, so a link copied out of WeChat or a poster campaign link opened the app on nothing (OWNER GOAL P0: a share link that goes nowhere) | new `AppUniversalLinkRouter.withoutShareTracking(_:)` drops only `isappinstalled`, `utm_*` and `from` ∈ singlemessage / groupmessage / timeline before routing; `from=fabu|citynode` (publish/temp) and every other key stay, so unknown keys still reject. Core test `testWeChatAndCampaignTrackingItemsDoNotBreakAShareLink` (Tests/CoreTests/WeChatLaunchAndAppLinkTests.swift). Level B | fixed (not compiled here) |
Gates: scaffold ok, a11y 0 new, ratchet 46 / baseline 46 / new 0, design consistency PASS; contract checks for the router (associated domains, appsec, marketing entry) OK. Not compiled here. Open rows in file order: only (1) "漫游护照与工具" hub sheet (owner Q9, coordinator). **Half done.**

## Run 11-29 ~16:xx UTC (hourly, A lane) — merged combined-r7 (clean)
Fetched; merged `origin/ui/combined-r7` into `origin/mp/r3-nav` 4aed3df94 (clean). Brief re-read through the 15:00 raw-string note: no new coordinator finding for mp-nav (sweep index still build 8b103a0d8). `k60-states-r3.md` has two new `→ nav` rows, **458** (entry landing) and **469** (usage consent read). Open rows in file order: (1) "漫游护照与工具" hub sheet (owner Q9, coordinator) | (2) k60 row 458 | (3) k60 row 469. Split: A = (1)+(2), B = (3).

| Row | MP → native | before | after | status |
|---|---|---|---|---|
| (2) k60-states row 458 → nav: 入口落地 Entry door landing states | MP `pages/index/index.js` door / invite scene landings → App/NativeEntryLandingView.swift `SessionDoorInviterView` (:16) and `doorDestination` `case nil` (:156) | inviter sheet with the door queue off showed a bare `ContentUnavailableView("door.disabled")` with no action (a dead end after a link); a door code resolving showed a full-page `ProgressView` (P42) | `RouteUnavailableState(identifier: "door.disabled", title: Text("door.disabled"))` (shared state, 返回 / Back when presented); resolving → `CYSkeleton(variant: .detail, label: "door.resolving")` top-aligned. Test `Tests/ContractChecks/test_mp_nav_entry_landing_states.py` (2). Level C | fixed (not compiled here) |
Gates: scaffold ok, a11y 0 new, ratchet 46 / baseline 46 / new 0, design consistency PASS; new test 2 OK. Not compiled here. Open rows in file order: (1) "漫游护照与工具" hub sheet (owner Q9, coordinator) | (3) k60 row 469 (B half). **Half done.**

## Run 11-29 ~16:3x UTC (half-hourly, A lane) — merged combined-r7 832c613b9 (clean)
Fetched; merged `origin/ui/combined-r7` 832c613b9 into `origin/mp/r3-nav` 0fc991ff6 (clean; K60 Core contract tests, none in the nav area). Brief re-read through the 15:00 raw-string note: no new coordinator finding for mp-nav (sweep index still build 8b103a0d8, mp-nav sheets clean). `k60-states-r3.md` `→ nav` rows: no new ones since 458 / 469. No `lane-layout` rows for nav in `cursor-k50-*`. Re-scan without a new row needed: MP `wx.openPrivacyContract` (about, privacy sheet, privacy gate) → every native site opens `SettingsLegalDocumentView` / `PrivacyProtectionView` (US legal texts are an owner blocker, not worked around); subscribe-message `page` paths from `ui-cur-push.md` (`subpackageMember/order/order`, `pages/coop/list/index?tab=sent`, `subpackageA/pages/myproject/index`) all have `MiniProgramPageLink` rules and catalog screens; associated domain `www.chengyinhub.com` matches `AppUniversalLinkRouter.defaultDomain`. Row 469 is B's half; `mp-nav-b` (15:59) has not taken it yet.
Gates: docs only (no Swift change). Open rows in file order: (1) "漫游护照与工具" hub sheet (owner Q9, coordinator) | (3) k60 row 469 (B half). **Half done.** Run stopped.

## Run 11-29 ~17:xx UTC (hourly, A lane) — `origin/mp/r3-nav` c5a392f8d + combined-r7 8496c3abb (fast-forward)
Fetched; merged `origin/ui/combined-r7` 8496c3abb (fast-forward). Brief re-read through the 15:00 raw-string note: no new coordinator finding for mp-nav (sweep index still build 8b103a0d8, mp-nav sheets clean). Row (3) k60 row 469 usage consent read: **done (B lane)**, `mp-nav-b` a3388f55c. `k60-states-r3.md` (`mp/r3-k60-states` 989fe06ef): no new `→ nav` rows. Re-scan of every in-app `ShareLink` URL against the MP `onShareAppMessage` paths and the router: all build the https universal link through `PublicContentShareLink` and parse back (`PublicContentShareLinkTests`), except the roam footprint share.

| Row | MP → native | before | after | status |
|---|---|---|---|---|
| (23) 分享漫游足迹 (roam footprint share link, RSESS-2) | MP `subpackageRoam/session/index.js:34` `sharePath(token)` = `/subpackageRoam/session/index?shareToken=`, onShareAppMessage :577-587 → App/RoamShareLinkRow.swift `ShareLink(item: RoamShareSnapshotPublisher.link(token:))`, Core/RoamShareSnapshotPublisher.swift:59 | the shared link was `chein://mp/subpackageRoam/session/index?shareToken=…`: WeChat / Messages show a custom scheme as plain text, and a friend without the app opens nothing; every other share (topic, activity, club, team, place, route…) already sends `https://www.chengyinhub.com/<MP path>` | new `PublicContentShareLink.roamSession(shareToken:)` (32-hex token only, built by `reviewedPage`, kept only when the universal-link parser reads the same MP page back); `RoamShareSnapshotPublisher.link(token:)` returns it first and keeps `chein://mp/…` only as the fallback when the China host is not the reviewed one. The link already routes in the app (`AppUniversalLinkRouter` → `MiniProgramPageLink` session rule → `RoamSharedFootprintView`, `InboundLinkCatalogTests:79`) and is in `docs/release/aasa.json`. Publish / retry / dormant states unchanged. Test `PublicContentShareLinkTests.testRoamFootprintShareIsTheMiniProgramSessionLinkThatRoutesBack`. Level B | done → fixed (not compiled here) |

Gates: scaffold ok, a11y 0 new, ratchet 46 / baseline 46 / new 0, design consistency PASS. Not compiled here. Open rows in file order: only (1) "漫游护照与工具" hub sheet (owner Q9, coordinator). **Half done.**

## Run 11-29 ~17:3x UTC (half-hourly, A lane) — merged combined-r7 b3f7e9148 (receipt conflict only: both runs kept)
Fetched; `origin/mp/r3-nav` f8165e558 + `origin/ui/combined-r7` b3f7e9148 (conflict only in this receipt; stray conflict markers removed, every run kept). Brief re-read through the 15:00 raw-string note: no new coordinator finding for mp-nav (sweep index still build 8b103a0d8). `k60-states-r3.md`: no new `→ nav` rows (21, 53, 137, 190, 191, 358, 458, 469 all done). Next edge without a row: MP `wx.setClipboardData` of a URL (the MP's only way out to another site).

| Row | MP → native | before | after | status |
|---|---|---|---|---|
| (24) 资料来源 来源 N + 网上怎么说 quotes (external source links) | MP `pages/roam/index.js:5837-5840` `copyEntrySource`, `:5907-5910` `copyPaceSource`, `subpackageRoam/nearby/index.js:1033-1036` `onPoiQuote` (all copy the URL: "小程序打不开外站") → App/NativeR2/MapHome/RoamMapHomePlaceNote.swift `RoamPlaceNoteRows` (entry place / pace card / live session), App/RoamNearbyParityExtras.swift `quotes` | tapping 来源 N or a quote card only wrote the URL to the clipboard (an MP limitation carried into the app); the place card's own 资料来源 row already opened the page, so the same link behaved two ways | 来源 N is a `Link` (https only) with a 44 pt copy button beside it (`roam.placeNote.copyLink`, hint `roam.placeNote.openHint` / `copyHint`), same pattern as `sourcesRow`; quote cards are a `Link` to the cited https page, caption 查看原文 / Read source, copy link in `.contextMenu` and as a VoiceOver custom action. Two new keys (en + zh-Hans). Test `Tests/ContractChecks/test_mp_nav_source_links_open.py` (3). Level C | fixed (not compiled here) |
Gates: scaffold ok, a11y 0 new, ratchet 46 / baseline 46 / new 0, design consistency PASS; new test 3 OK. Not compiled here. Open rows in file order: only (1) "漫游护照与工具" hub sheet (owner Q9, coordinator). **Half done.**

## Run 11-29 ~18:xx UTC (hourly, A lane) — merged combined-r7 (receipt conflict only: both runs kept)
Fetched; merged `origin/ui/combined-r7` into `origin/mp/r3-nav` c5a3be16e (conflict only in this receipt; combined lacked the 17:3x run, kept). Brief re-read through the 15:00 raw-string note: no new coordinator finding for mp-nav (sweep index still build 8b103a0d8). `k60-states-r3.md`: no new `→ nav` rows. B lane (`mp-nav-b-r3.md`): half done, nothing in progress. Share-card ticket-source capture (`utils/ticket-source.js` → `TopicClubShareLink`) already carried. Next edge without a row: MP `app.js onPageNotFound`.

| Row | MP → native | before | after | status |
|---|---|---|---|---|
| (25) 页面不存在 (onPageNotFound: retired / unknown page links) | MP `app.js:163` `onPageNotFound` → `utils/app-update.js:80-95` `handlePageNotFound` (reLaunch home) + `retiredPageTarget` (F14c: `pages/topic/catalog/detail?id=N` → `pages/topic/index/index?id=N`) → Core/AppUniversalLinkRouter.swift `fallback(_:)`, App/MPParityDeepLinkEntry.swift `receiveUniversalLink` | the AASA claims `/app/*`, so iOS opens the app for every `/app/…` link; one the router rejects (retired collection detail, a removed page, a malformed id) was dropped silently: the app came forward and stayed on whatever screen was open (a dead end after tapping a link) | `receiveUniversalLink` uses `route(url) ?? fallback(url)`: retired `…/pages/topic/catalog/detail?id=N` (bare, `/app/pages/…`, `/app/mp/pages/…`; id `^\d{1,19}$` as the MP) opens topic N, anything else on the verified origin opens home, like the MP reLaunch. Foreign hosts, `http`, and the WeChat SDK callback `/app/wx…` stay nil (SDK drivers own it). `receiveNativeURL` (chein:// / openURL) unchanged. Test `AppUniversalLinkRouterTests.testUnroutableLinksFollowTheMiniProgramPageNotFoundFallback`. Level C | fixed (not compiled here) |
Gates: scaffold ok (page route table regenerated: `MiniProgramPage.topicCatalogDetail` → `AppRoute.unsupported`, the tool lists every MP path literal), a11y 0 new, ratchet 46 / baseline 46 / new 0, design consistency PASS. Not compiled here. Open rows in file order: only (1) "漫游护照与工具" hub sheet (owner Q9, coordinator). **Half done.**

## Run 11-29 ~18:3x UTC (half-hourly, A lane) — merged combined-r7 (receipt conflict only: both runs kept)
Fetched; merged `origin/ui/combined-r7` into `origin/mp/r3-nav` 4d8a385ab (conflict only in this receipt; combined lacked the 18:xx run, kept). Brief re-read through the 15:00 raw-string note: no new coordinator finding for mp-nav (sweep index still build 8b103a0d8). `k60-states-r3.md`: no new `→ nav` rows. `mp-nav-b`: half done, nothing in progress. Next edge without a row: row (25) gave universal links the MP `onPageNotFound`; notification taps did not have it.

| Row | MP → native | before | after | status |
|---|---|---|---|---|
| (26) 订阅消息 / push tap on a page the app cannot route | MP subscribe-message `page` → `app.js:163` `onPageNotFound` → `utils/app-update.js:80-95` `handlePageNotFound` / `retiredPageTarget` → App/MPParityDeepLinkEntry.swift `MPNotificationTapRouter.route`, Core/NativeEntryRouting.swift `PushTapRouter.pageNotFoundIntent(page:)` | a push whose `page` no rule accepted (retired collection detail, a removed page, a malformed id) was dropped: the tap brought the app forward on whatever screen was open (a dead end after a tap) | banner tap and island tap: routed page first; otherwise retired `pages/topic/catalog/detail?id=N` → topic N, any other source path → home (MP reLaunch). Empty page, a scheme (`https://`, `weixin://`), a `//host`, a backslash or control characters route nothing, as before. A City notice that named its place (territory id) opens the place and never falls back; 稍后 / dismiss still never open. Reuses `AppUniversalLinkRouter.retiredCatalogTopicID`. Tests: `NativeEntryRoutingTests.testPushPageNotFoundFollowsTheMiniProgramFallback`, `Tests/ContractChecks/test_mp_nav_push_page_not_found.py` (2). Level C | fixed (not compiled here) |
Gates: scaffold ok, a11y 0 new, ratchet 46 / baseline 46 / new 0, design consistency PASS; new contract test 2 OK. Not compiled here. Open rows in file order: only (1) "漫游护照与工具" hub sheet (owner Q9, coordinator). **Half done.**

## Run 11-29 ~19:0x UTC (hourly, A lane) — merged combined-r7 (receipt conflict only: both runs kept)
Fetched; merged `origin/ui/combined-r7` 0d9b46e99 into `origin/mp/r3-nav` b026e093e (conflict only in this receipt, kept the 18:3x run). Brief re-read through the 15:00 raw-string note: no new coordinator finding for mp-nav (sweep index still build 8b103a0d8). `k60-states-r3.md`: no new `→ nav` rows. `mp-nav-b`: half done (658b45433), nothing in progress. Re-scan of URL-scheme callbacks (`CFBundleURLTypes` vs every `onOpenURL` handler in `AppSession.swift:7192`): `chein` ✓, WeChat `$(QUESTIFY_WECHAT_APP_ID)` ✓, Alipay return **missing**.

| Row | MP → native | before | after | status |
|---|---|---|---|---|
| (27) 支付宝支付 → 返回 App (Alipay app-pay return, `<scheme>://safepay/…`) | MP pays in-host (`wx.requestPayment`, no app switch); app: `App/AlipayPaymentDriver.swift` / `Core/AlipaySDKPaymentAdapter.swift` `acceptsURL` → `AppSession.handleAlipayReturn` (`App/AppSession.swift:7192` onOpenURL chain) → `Config/Info.plist` `CFBundleURLTypes` | the adapter hands Alipay `QuestifyAlipayAppScheme` as `fromScheme` and waits for `<scheme>://safepay`, but no URL type registered that scheme (`docs/release/owner-values.md` left it to `fix/1128-wechat-login`, which added only `weixin` + `chein`). Once the owner sets the scheme, Alipay's 返回商家 would not reach the app: the player is left in Alipay and the pay step only ends on a manual switch-back | URL type `alipay-return` = `$(QUESTIFY_ALIPAY_RETURN_URL_SCHEME)`, filled in `Config/Base.xcconfig` from `QUESTIFY_ALIPAY_APP_SCHEME` (`:default=chein-alipay-unset`, a valid scheme no Alipay return uses, so the unset build stays Alipay-off: `QuestifyAlipayAppScheme` still empty). `alipays` added to `LSApplicationQueriesSchemes` (SDK installed-app check). Owner doc: the one value now registers the return; never `chein` (read first by `receiveCheinURL`). Tests: new `Tests/ContractChecks/test_mp_nav_alipay_return_url_type.py` (3), `test_universal_link_associated_domains.py` pins updated (3 URL types, `alipays`). Level C | fixed (not compiled here) |
Gates: scaffold ok, a11y 0 new, ratchet 46 / baseline 46 / new 0, design consistency PASS; new contract test 3 OK, the 8 other Info.plist contract files 62 OK. Not compiled here (no Swift change). Open rows in file order: only (1) "漫游护照与工具" hub sheet (owner Q9, coordinator). **Half done.**

## Run 11-29 ~19:3x UTC (half-hourly, A lane) — merged combined-r7 47f86a147 (receipt conflict only: both runs kept)
Fetched; branch at `origin/mp/r3-nav` d9713844e, merged `origin/ui/combined-r7` 47f86a147 (conflict only in this receipt). Brief re-read through the 15:00 raw-string note: no new coordinator finding for mp-nav (sweep index still build 8b103a0d8). `k60-states-r3.md` `→ nav` rows 358 / 458 / 469 re-verified in code (CYSkeleton / RouteUnavailableState present). Inbox 发件箱 invite cards → `CooperationInviteDetailView` push (MP `openInvite` navigateTo invite-detail): OK. Next edge without a row: the system notification-settings link.

| Row | MP → native | before | after | status |
|---|---|---|---|---|
| (28) iOS Settings › 城瘾 › 通知 › "城瘾 通知设置" link | MP subscribe-message switches live on 设置 (`pages/shezhi/shezhi`); app: every `requestAuthorization` (App/NativeNotificationPermissionAdapter.swift, App/CityKit/CityNotifications.swift, App/IMInviteReminderController.swift, App/AppleLocalReminderProvider.swift) → `MPNotificationTapRouter` (App/MPParityDeepLinkEntry.swift) | the app never asked with `.providesAppNotificationSettings`, so iOS showed no in-app settings link, and the delegate had no `openSettingsFor`: a player turning notifications down in iOS had no way back to the app's own notification rows | all four requests add `.providesAppNotificationSettings` (no new prompt; the option rides the same request); `userNotificationCenter(_:openSettingsFor:)` opens `pages/shezhi/shezhi` through the tap router, so 设置 lands pushed on 首页 with system back like every landed page (`HomeLanding.page`). Pins updated: `test_im_coop_invite_strip_wiring.py`, `test_i03_notification_blacklist_closeout.py` (option added, one-line reason: this row). New test `Tests/ContractChecks/test_mp_nav_notification_settings_link.py` (3). Level C | fixed (not compiled here) |
Gates: scaffold ok, a11y 0 new, ratchet 46 / baseline 46 / new 0, design consistency PASS; new test 3 OK + 2 updated pin files 16 OK. Not compiled here. Open rows in file order: only (1) "漫游护照与工具" hub sheet (owner Q9, coordinator). **Half done.**

## Run 11-29 ~20:xx UTC (hourly, A lane) — merged combined-r7 acc8cbab0 (receipt conflict only: both runs kept)
Fetched; branch at `origin/mp/r3-nav` fb9ae27cf, merged `origin/ui/combined-r7` acc8cbab0 (conflict only in this receipt; combined lacked the 19:3x run, kept). Brief re-read through the 15:00 raw-string note: no new coordinator finding for mp-nav (sweep index still build 8b103a0d8). `k60-states-r3.md`: no new `→ nav` rows. `mp-nav-b` (71dc4941a): half done, nothing in progress. Re-scan of widget / Live Activity / App Intent / control link targets (`QuestWidgetLinks`, `QuestWidgetBoard`, `QuestAppIntentRoute`, `QuestControlRouteIntent` + parked route on scene active): all land on reviewed pages; the event countdown Live Activity did not reach the ticket the home-screen widget reaches.

| Row | MP → native | before | after | status |
|---|---|---|---|---|
| (29) Event countdown Live Activity ("Starts in mm:ss · 加入", Lock Screen + Dynamic Island) | MP has no Live Activity; the destination is the ticket's check-in pass (MP 票夹 `subpackageMember/signup/index` → pass), the same target row (9) gave the home-screen countdown widget (`chein://ticket/<id>`) | tap and 加入 opened the 票夹 list (`QuestWidgetLinks.wallet`): at the venue gate the player had to find the ticket again. The activity also used one fixed key (`event.next`), so when the next ticket changed only the timer updated and the old ticket's title / place stayed | `QuestLiveActivityAttributes.ticketID` (optional, so activities from an older build still decode; link target only, never shown); `QuestLiveActivityMapping.event` sets it from `TicketWalletTicket.id` and keys one activity per ticket (`eventActivityKey(ticketID:)`, the "no ticket in window" end now ends whichever is running); `QuestLiveActivityCenter` passes it into the attributes and re-adopts an orphan under its ticket key; widget `widgetURL` (×2) and 加入 use `QuestWidgetLinks.liveActivity(.event, ticketID:)` / `eventTicket(_:)` → `chein://ticket/<id>` (票夹 when absent). `chein://ticket` replay keeps its sign-in wait (`RootPresentationCoordinator.takeLink`). Swift test `QuestLiveActivityComponentsTests` updated (one-line reason: this row); new `Tests/ContractChecks/test_mp_nav_event_live_activity_ticket_link.py` (3). Level C | fixed (not compiled here) |
Gates: scaffold ok, a11y 0 new, ratchet 46 / baseline 46 / new 0, design consistency PASS; new contract test 3 OK, `test_k50_r05_cold_start` OK. Not compiled here. Open rows in file order: only (1) "漫游护照与工具" hub sheet (owner Q9, coordinator). **Half done.**

## Run 11-29 ~20:3x UTC (half-hourly, A lane) — merged combined-r7 (receipt conflict only: both runs kept)
Fetched; branch at `origin/mp/r3-nav` 116ee0ab2, merged `origin/ui/combined-r7` (conflict only in this receipt; kept the 20:xx run). Brief re-read through the 15:00 raw-string note: no new coordinator finding for mp-nav (sweep index still build 8b103a0d8). `k60-states-r3.md`: no new `→ nav` rows. `mp-nav-b`: half done, nothing in progress. Contract cleanup `/api/compliance/usage-records` stays closed (H-16). Next edge without a row: MP `wx.navigateBack` after an action (row (11) swept only navigateTo / redirectTo / reLaunch / switchTab). MP has no `navigateToMiniProgram` / `web-view` edges; `open-type="contact"` edges are mp-mine / mp-club rows.

| Row | MP → native | before | after | status |
|---|---|---|---|---|
| (30) 队伍详情 › 加入队伍 › 加入成功 › 查看队伍 | MP `pages/team/join/index.js:229-237` `goDetail`: page under join is `pages/team/detail/index` → `navigateBack` (detail re-reads in `onShow`, detail.js:82), else `redirectTo` detail → App/TeamHomeView.swift `TeamDetailView` (`teamPage.joinRoute` push, `invitationActions`) | from a team detail, 加入队伍 pushed the invitation; after joining, 查看队伍 pushed a second `TeamDetailView` on top (detail → join → detail): back went to the stale join page, then to the old detail | the invitation pushed by `teamPage.joinRoute` carries `returnsToTeamDetail: true`; once joined (post-join id or `joined == true`) its 查看队伍 is a `dismiss()` button (`team.invitation.backToDetail`), and the detail below reads again as it reappears (`.task`). Link / door / QR entries (`NativeEntryLandingView`, `NativeNavigationCompletionViews`) keep the push, matching MP `redirectTo`. Test `Tests/ContractChecks/test_mp_nav_team_join_back_to_detail.py` (3); the 9 other team contract files OK. Level C | fixed (not compiled here) |
Gates: scaffold ok, a11y 0 new, ratchet 46 / baseline 46 / new 0, design consistency PASS; new contract test 3 OK. Not compiled here. Open rows in file order: only (1) "漫游护照与工具" hub sheet (owner Q9, coordinator). **Half done.**

## Run 11-29 ~21:xx UTC (hourly, A lane) — merged combined-r7 (receipt conflict only: kept both runs)
Fetched; branch at `origin/mp/r3-nav` 07aae5caf, merged `origin/ui/combined-r7` 15b76d486 (conflict only in this receipt; kept the row (30) run). Brief re-read through the 11-29 15:00 raw-string note: no new coordinator finding for mp-nav (sweep index still build 8b103a0d8). `k60-states-r3.md` `→ nav` rows 21, 53, 137, 190, 191, 358, 458, 469 all done; no new `→ nav` row. `mp-nav-b`: half done, nothing in progress.
Continued the `wx.navigateBack`-after-action sweep from row (30), every non-merchant MP page with an action-driven `navigateBack`:
- `subpackageMember/report-detail` `goMine` (from 我的举报 → back, else push the list): already `MemberReportProgressDetailView.returnsToList` (`dismiss()` vs `NavigationLink`), no change.
- `subpackageMember/complaint` submit → 投诉已提交 → back after 1.2 s: already `ProfileComplaintPreparationView` (toast, 1.2 s, `dismiss()`), no change.
- `pages/team/detail` quit / disband → back to 我的队伍: already `TeamDetailView.followUpConfirmedWrite` (0.9 s, `dismiss()`), no change.
- `pages/club/detail` / `pages/club/edit` 解散 → back: mp-club rows (CLB-r11-edit-01, `ClubGovernanceCommandForm` `dissolvedReturn`), no change.
- `subpackageA/pages/infomationdetail` back / missing-param back: K50 row above, no change.
- `pages/coop/invite-detail` `goDeposit` (deposit lives on the coop list, merchant money path): out of scope (merchant).
- `pages/privacy`, `pages/agreement`, `pages/addressinfo`, `pages/club/notify|roles|topic-detail`, `subpackageRoam/citynode-code`: root-stack fallbacks only (MP has no native back on a deep-linked first page); the native stack always has system back or the landing's own close, so no edge.
Router coverage re-checked: all 168 MP pages in `app.json` are named in `Core/MiniProgramPageLink.swift` except `pages/club/settlement|payout-receiver` (owner money pages) and three `pages/merchant/*` pages (merchant, out of scope); `pages/club/badges|customers|edit|workbench` are keyed by the `clubKeyed` loop (line 66). Pattern re-scan after the merge: `.navigationBarTitleDisplayMode(.large)` only on the 首页 root and `CYPlayerKit` root header; no player view with a title lacks a display mode / pushed chrome. Contract checks: `test_mp_nav*` 42 OK, plus the deep-link / universal-link / push-tap / team files OK.
Gates: scaffold ok, a11y 0 new, ratchet 46 / baseline 46 / new 0, design consistency PASS. No code change this run. Open rows in file order: only (1) "漫游护照与工具" hub sheet (owner Q9, coordinator). **Half done.**

## Run 11-29 ~21:3x UTC (half-hourly, A lane) — `origin/mp/r3-nav` 36d8dbf7a (holds combined-r7 80f25aa02)
Fetched; branch already at `origin/mp/r3-nav` 36d8dbf7a, combined-r7 80f25aa02 already merged (nothing to rebase). Brief re-read through the 11-29 15:00 raw-string note: no new coordinator finding for mp-nav (sweep index still build 8b103a0d8). `mp-nav-b` (aef379415): half done, nothing in progress.
Re-scan for edges without a row:
- MP `wx.scanCode` callers: `subpackageMember/components/cy/profile` `goScanQR` is merchant ticket verification (out of scope); play / playkit / roam POI / event-attendance / club-detail scans are in-page actions of mp-journey / mp-roam / mp-activity / mp-club, not navigation edges.
- MP `app.js` guest write 401 → `requireLogin` → replay once: app already parks the action in `QuestifyApp.resumeAfterSignIn` (App/QuestifyApp.swift:315, 478-490); no change.
- MP `app.js` `onUnhandledRejection` (log only), `getEnterOptionsSync` (door-scene home guard, row (20)): no navigation edge left. MP has no `onNetworkStatusChange` / `onThemeChange` / `navigateBackMiniProgram` / `exitMiniProgram`.
No code change this run. Open rows in file order: only (1) "漫游护照与工具" hub sheet (owner Q9, coordinator). **Half done.**

## Run 11-29 ~22:xx UTC (hourly, A lane) — merged combined-r7 a0ed12c5c (clean)
Fetched; branch at `origin/mp/r3-nav` dfa7562c1, merged `origin/ui/combined-r7` a0ed12c5c (clean). Brief re-read through the 11-29 15:00 raw-string note: no new coordinator finding for mp-nav (sweep index still build 8b103a0d8). `mp-nav-b` (21:5x): half done, nothing in progress. No new `→ nav` rows.
Re-scan, MP result-passing edges (`navigateTo` `events:` / `getOpenerEventChannel`, non-merchant), continuing the row (30) back-navigation sweep:
- `pages/activity/baoming` 添加参与人 → `pages/addressinfo?mode=participant` `addressAdded` (reload list, select the new row, hide popup): already `RegistrationSheetView` add-participant sheet `onCreated` → `flow.selectCreatedParticipant`, `onSaved` → `loadParticipants`. No change.
- `pages/activity/baoming` 选择参与人 → `pages/address?mode=participant` `addressSelected`: in-sheet participant picker on native (no push), selection applies directly. No change.
- `pages/topic/index` self-play checkout 去补全 → `pages/address?mode=participant` `addressSelected` (stores the selected id): native follows the MP 1122 in-sheet path (`TopicDetailView` 还差姓名和手机号 → 去填写 contact sheet, no page switch, order resumes). No change.
- `pages/crop`, `pages/publish/*`, `pages/play/index`, `pages/club/customers|customer-detail|join-requests`: in-page tool returns of mp-publish / mp-journey / mp-club (customers = merchant); not navigation edges.
Gates: docs only (no Swift change). Open rows in file order: only (1) "漫游护照与工具" hub sheet (owner Q9, coordinator). **Half done.** Run stopped.

## Run 11-29 ~23:xx UTC (half-hourly, A lane) — merged combined-r7 92a6b3daf (clean)
Fetched; branch at `origin/mp/r3-nav` 691e165cf, merged `origin/ui/combined-r7` 92a6b3daf (clean; K60 Core contract tests and area-lane merges, none in the nav area). Brief re-read through the 11-29 15:00 raw-string note: no new coordinator finding for mp-nav (sweep index still build 8b103a0d8, mp-nav sheets clean). `k60-states-r3.md` `→ nav` rows 358 / 458 / 469 already done; no new ones. `mp-nav-b` (b9446b629): half empty.
Re-scan, iOS system entry points without a row:
- Home-screen quick actions (`UIApplicationShortcutItems` / `shortcutItem`), Spotlight (`CSSearchableItem`) and Handoff activity types (`NSUserActivityTypes`): none in the app, and the MP has no equivalent entry (no `wx.addShortcut` / desktop entry). OWNER RULE: no entry the MP does not have, so none added.
- Universal-link continuation: `App/QuestifyApp.swift:922` `.onContinueUserActivity(NSUserActivityTypeBrowsingWeb)` → `receiveUniversalLink` (rows (22), (25) fallback) is the only activity type; nothing else to route.
Gates: docs only (no Swift change). Open rows in file order: only (1) "漫游护照与工具" hub sheet (owner Q9, coordinator). **Half done.** Run stopped.

## Run 11-29 ~hourly (A lane) — merged combined-r7 1748c70aa (clean)
Fetched; branch at `origin/mp/r3-nav` a5af82137, merged `origin/ui/combined-r7` 1748c70aa (clean; K60 Core contract tests, none in the nav area). Brief re-read through the 11-29 15:00 raw-string note: no new coordinator finding for mp-nav (sweep index still build 8b103a0d8). `k60-states-r3.md` `→ nav` rows 137 / 190 / 191 / 358 / 458 / 469 all done; no new ones.
Re-scan, notification destinations in the system chat (MP `subpackageB/pages/im/chat` type 2 `loadReportEntry` / `openReportMine`, `list/report-notices.js`):

| Row | MP edge → native | before | after | status |
|---|---|---|---|---|
| (31) 城瘾小助手 → 我的举报 unread count | MP chat.js:190 `onShow` → `loadReportEntry` (GET `/api/v1/community/notifications`, REPORT_* unread) and :219 `openReportMine` (POST `…/{id}/read` per unread notice, then re-read on return) → App/IMDriftEntries.swift `IMReportProgressEntry`, App/CloudB3Production.swift `CloudB3RootModifier` | the count was read once per account at root mount; coming back from 我的举报 (or after 标为已读 on the governance page) the badge kept the old number until relaunch (wrong number, OWNER GOAL P0) | new `imReportProgressRefresh` environment action; the row's `.task` re-reads the count every time it appears (same account guard as the first read), so the badge follows the server `read_at`. Level B, navigation only. Not compiled here | fixed (partial) |

Not done in (31): the MP also marks the REPORT_* notices read when 我的举报 opens. Native keeps mark-read inside `SquareGovernanceCoordinator` (review → confirm, dispatch journal; `ReportProgressUnreadReader.markOpened` deliberately never writes), so an automatic mark-read on tap is a governance decision, not a nav edge → For other lanes (square governance owner / coordinator): decide whether the 我的举报 entry may mark its REPORT_* notices read on open as the MP does.
Gates: scaffold ok, a11y 0 new, ratchet 46 / baseline 46 / new 0, design consistency PASS. Open rows in file order: (1) "漫游护照与工具" hub sheet (owner Q9, coordinator); (31) mark-read on open (governance decision, handed off). **Half done.**

## Run 11-30 ~00:xx UTC (half-hourly, A lane) — merged combined-r7 f8864fbf2 (clean)
Fetched; branch at `origin/mp/r3-nav` 9f38b3ae6, merged `origin/ui/combined-r7` f8864fbf2 (clean, 54 files from the area lanes, none in the nav area). Brief re-read through the 11-29 15:00 raw-string note: no new coordinator finding for mp-nav (sweep index still build 8b103a0d8). `k60-states-r3.md` `→ nav` rows all done. Re-read last run's (31) code: types and actor isolation match the existing `.task` read.
Re-scan, notification destinations → return edges (MP `onShow` re-reads, continuing (31)):

| Row | MP edge → native | before | after | status |
|---|---|---|---|---|
| (32) 消息 → 聊天 → Back: unread count | MP `subpackageB/pages/im/list/index.js:54` `onShow` (`loadConversations(true)` on return; comment "从聊天页返回时刷新未读/最后一条") after `chat/index.js` `markRead` (`api/im/read`) → App/MessagingHistoryView.swift `markReadAfterFirstPage`, App/MessagingHomeView.swift `conversationInvalidation(for:)`, App/MessagingComponents.swift `MessagingReadScreenModel.appear` | the list keeps its completed snapshot on Back; the chat's read-on-open (plain MP `api/im/read` and the reviewed read) never told the list, so the row's unread badge stayed after reading (wrong number, OWNER GOAL P0). Only the Controls sheet's 标为已读 invalidated it | a successful plain read, and a reviewed read that ends `.acknowledged(.read)`, call the chat's `onConversationMutationAccepted(scope)` (same hook as the Controls sheet), so the list marks itself stale and re-reads on Back. Failures stay silent like the MP. Test `Tests/ContractChecks/test_mp_nav_inbox_unread_after_chat.py` (3). Level B. Not compiled here | fixed (not compiled here) |
Gates: scaffold ok, a11y 0 new, ratchet 46 / baseline 46 / new 0, design consistency PASS; new contract test 3 OK. Not compiled here. Open rows in file order: (1) "漫游护照与工具" hub sheet (owner Q9, coordinator); (31) mark-read on open (governance decision, handed off). **Half done.**

## Run 11-30 ~hourly (A lane) — merged combined-r7 02224f2da (clean)
Fetched; branch at `origin/mp/r3-nav` e6a1a3b58, merged `origin/ui/combined-r7` 02224f2da (clean). Brief re-read through the 11-29 15:00 raw-string note: no new coordinator finding for mp-nav (sweep index still build 8b103a0d8). `k60-states-r3.md` `→ nav` rows all done; no new ones. `mp-nav-b`: half empty.
Re-scan, MP system-settings edges (`wx.openSetting` / 去设置) on screens in the nav area: home city is row (19); scanner, roam, play, stamp camera, playkit and share-photo already open the app's Settings page (`openSettingsURLString` in their own lanes' files); `openDocument` is merchant only; `previewImage` / `chooseLocation` / `setClipboardData` are in-page tools, not edges. One gap, in the 私信 voice compose (row (8)'s screen):

| Row | MP edge → native | before | after | status |
|---|---|---|---|---|
| (33) 私信语音 → microphone off → 去设置 (level C) | MP pattern `wx.openSetting` (去设置) for a denied permission (`pages/play/utils/play-location-once.js`, `playkit/utils/media-denied.js`); the MP chat has no recorder, the voice compose is app-only → App/IMVoiceViews.swift `IMVoiceComposeView` (`microphoneSettings`, `beginRecording`, `clearMicrophoneDeniedIfGranted`), App/IMVoiceDevice.swift `microphoneDenied` | a denied microphone threw `IMVoiceFailure.unavailable` and showed the red "无法录音或播放，未发送任何内容。" line on every 开始录音 tap, with no way to turn the microphone on (OWNER GOAL P0 dead end) | a failed record reads `AVAudioApplication.shared.recordPermission`; when denied the screen shows "麦克风权限已关闭，请在设置中开启后再录音。 / Microphone access is off. Turn it on in Settings to record a voice message." (secondary, `mic.slash`) and a `.bordered` 打开设置 / Open Settings button (`CYPermissionPrimer.openSettings`, the app's own Settings page); coming back active with the microphone on clears the note. Other device failures keep the red line. New key `d7.imVoice.micDenied` (en + zh-Hans); button reuses `d7.notifyPermission.settings`. Test `Tests/ContractChecks/test_mp_nav_im_voice_microphone_settings.py` (4 OK) | done |
Gates: scaffold ok, a11y 0 new, ratchet 46 / baseline 46 / new 0, design consistency PASS; new contract test 4 OK. Not compiled here. Open rows in file order: (1) "漫游护照与工具" hub sheet (owner Q9, coordinator); (31) mark-read on open (governance decision, handed off). **Half done.**

## Run 11-30 ~00:3x UTC (half-hourly, A lane) — merged combined-r7 832872ef5 (clean)
Fetched; branch at `origin/mp/r3-nav` edebf9870, merged `origin/ui/combined-r7` 832872ef5 (clean, area-lane merges, none in the nav area). Brief re-read through the 11-29 15:00 raw-string note: no new coordinator finding for mp-nav (sweep index still build 8b103a0d8); contract-cleanup row `/api/compliance/usage-records` and the round-4 `read_to` row stay closed (rows at lines 157 / 232).
Re-scan, MP return edges commented "从…返回" (non-merchant), continuing (31)/(32):
- `pages/mylike` onShow (mylike.js:74, re-read on return) → App/AccountCollectionFavoritesView.swift via `AccountCollectionReadLifecycle` (App/AccountCollectionComponents.swift:191): `.task(id: key)` runs again each time the list reappears after a pushed topic/post, so an unfavourite in the detail shows on Back. No change.
- `subpackageJourney/pages/landing` onShow account-switch re-read → App/JourneyLandingViews.swift `JourneyLandingHost` (JLAND-r7-1 re-read after the sign-in sheet closes). No change.
- `pages/club/edit`, `pages/publish/template-intro`, `pages/play/index` (E-C1 no replay): in-page locks of mp-club / mp-publish / mp-journey, not edges.

| Row | MP edge → native | before | after | status |
|---|---|---|---|---|
| (34) 漫游结算 → 漫游记录 → Back | MP pages/roam/index.js:5545 `openSettleHistory` (V-08 owner 10-29: close the settle screen first, then `navigateTo` `subpackageRoam/history`; Back lands on the roam home) → App/RoamFinishReportView.swift:337 `NavigationLink { RoamHistoryView }` inside the in-place report (App/RoamLiveSessionView.swift:603) | Back from 漫游记录 returns to the finished report; one more tap (完成) reaches the roam home | not changed here: the fix clears `finishReport` (RoamLiveSessionView.swift:636-643) before pushing history, which is mp-roam's session state and can't be checked without a compiler | → mp-roam |
Gates: docs only (no Swift change). Open rows in file order: (1) "漫游护照与工具" hub sheet (owner Q9, coordinator); (31) mark-read on open (governance decision, handed off); (34) → mp-roam. **Half done.**

### For other lanes
- **→ mp-roam (34):** settle 漫游记录 should close the report before pushing the history page so Back lands on the roam home (MP V-08, pages/roam/index.js:5545).

## Run 11-30 ~01:xx UTC (hourly, A lane): merged combined-r7 c1a3890ab (clean)
Fetched. The branch was at `origin/mp/r3-nav` 7170429ae; merged `origin/ui/combined-r7` c1a3890ab (clean, 40 files from area / k60 lanes, none in the nav area). Re-read the brief up to the 11-29 15:00 raw-string note: no new coordinator finding for mp-nav. The sweep index is still build 8b103a0d8, and the mp-nav sheets were re-viewed: inbox / home skeleton / login / onboarding / welcome all look right. The inbox preview line is the known coordinator item at line 623. `k60-states-r3.md` has no new `→ nav` rows. `mp-nav-b` (87a673220): half done.
Re-scan, edges without a row:
- **Subscribe-message destinations** (MP `utils/subscribe.js`: signupSuccess / activityStart / refund / coopInvited / coopStatus / recruit; roamRecall and clubInterest are not configured). The `page` of each template is set by the backend `WxSubscribeMsgService`, which is not in `origin/mp-source` (xcx only), so it can't be checked from here. On the app side, `MPNotificationTapRouter` routes any reviewed MP page in the `page` key, and an unknown page falls back to home (rows (26), (28)). Local reminders (`AppleLocalReminderProvider.topicPage`) and City notices (`CityNotifications`, territory + `page`) both carry a page. No change.
- **Dead ends** (OWNER GOAL P0): the hidden back button / nav bar appears only in live roam, free explore, the City roam root and the story-walking author (all audited before). In the nav area, `interactiveDismissDisabled` is conditional (`busy` / `isWorking` / `isInFlight` / dirty) everywhere except the consent gate (row (14), which has its own agree / leave actions) and `PaymentProviderReturnSheet`. That sheet's `.checking` state ends once `verifier.verify` returns, and `.unknown` / `.accessDenied` close it on their own, so no edge is missing.
Gates: docs only (no Swift change). Open rows in file order: (1) "漫游护照与工具" hub sheet (owner Q9, coordinator); (31) mark-read on open (governance decision, handed off); (34) → mp-roam. **Half done.** Run stopped.

## Run 11-30 ~01:3x UTC (half-hourly, A lane): merged combined-r7 b2f1a983e (clean)
Fetched. The branch was at `origin/mp/r3-nav` eec9cf906; merged `origin/ui/combined-r7` b2f1a983e (clean, 52 files from area / k60 lanes, none in the nav area). Brief re-read through the 11-29 15:00 raw-string note: no new coordinator finding for mp-nav (sweep index still build 8b103a0d8). New `k60-states-r3.md` rows: #748 `NativeRouteErrorView` (deep link can't open) is ✓ in every state, no hand-off; no new `→ nav` row. (34) still open on the mp-roam side (its continue 119 has no roam input).
Re-scan, system entry points without a row (widgets, Control Center, Siri / App Shortcuts):
- Home-screen widget links (`Core/QuestWidgetBoard.swift:110-125`: 票夹, 漫游记录, 消息, 找俱乐部, ticket pass, club detail) and Live Activity / next-stop links (`QuestWidgetLinks`: roam go, stamp album, 我参与的故事, 票夹): every MP path exists in `origin/mp-source` app.json and is in the reviewed-page list (`App/MPReviewedPageScreen.swift`); `chein://roam/go` parses to `.roamGo` (`Core/CheinDeepLink.swift:59`). No change.
- App Shortcuts (`App/QuestAppIntents.swift`): 3 intents through `MPNotificationTapRouter.open(pagePath:)`; titles / descriptions / short titles in `Localizable.xcstrings` and all 6 phrases in `AppShortcuts.xcstrings` have en + zh-Hans. No change.
- Control Center controls (`Core/QuestWidgetControlIntent.swift`): 开始漫游 → `pages/roam/index`, 签到 → `subpackageMember/signup/index`; extension parks the page, `QuestWidgetBoardPublisher.swift:103` opens it on activation; widget-extension catalog has all `widget.control.*` keys in both languages.

| Row | MP edge → native | before | after | status |
|---|---|---|---|---|
| (35) Control Center 签到 control → 票夹 | MP 票夹 `subpackageMember/signup/index` (入场码) → Core/QuestWidgetControlIntent.swift `QuestControlRoute.pagePath` | the doc comment still named the old target (`pages/activity/list/index`, activity list) while the code opens 票夹, which misleads the next lane | comment corrected to 票夹 (same target as `QuestWidgetBoard.myActivities`); no behaviour change | done |
Gates: scaffold ok, a11y 0 new, ratchet 46 / baseline 46 / new 0, design consistency PASS (comment-only Swift change). Open rows in file order: (1) "漫游护照与工具" hub sheet (owner Q9, coordinator); (31) mark-read on open (governance decision, handed off); (34) → mp-roam. **Half done.** Run stopped.

## Run 11-30 ~hourly (A lane): merged combined-r7 a55a84742 (clean)
Fetched. The branch was at `origin/mp/r3-nav` 13b40479f; merged `origin/ui/combined-r7` a55a84742 (clean, 32 files from activity / publish / club / journey lanes, none in the nav area). Brief re-read through the 11-29 15:00 raw-string note: no new coordinator finding for mp-nav (sweep index still build 8b103a0d8). `k60-states-r3.md` `→ nav` rows #358, #458 (A) and #469 (B lane) are all done; no new ones.
Re-scan, edges without a row:
- MP tab-bar badges (`wx.setTabBarBadge` / `showTabBarRedDot`): not used anywhere in `origin/mp-source`, so no native tab badge is owed; the app-icon badge (`NativeNotificationPermissionAdapter`) only sets a server-returned unread total and clears only on a returned zero. No change.
- Notification tap / foreground island / iOS notification-settings link (`MPNotificationTapRouter`, App/MPParityDeepLinkEntry.swift:123-235): page key, non-opening actions, City place and `onPageNotFound` fallback all match rows (26)-(28). No change.
Gates: docs only (no Swift change). Open rows in file order: (1) "漫游护照与工具" hub sheet (owner Q9, coordinator); (31) mark-read on open (governance decision, handed off); (34) → mp-roam. **Half done.** Run stopped.

## Run 11-30 ~02:xx UTC (half-hourly, A lane): merged combined-r7 ba5249920 (clean)
Fetched. The branch was at `origin/mp/r3-nav` 4af226543; merged `origin/ui/combined-r7` ba5249920 (clean, 48 files from states / roam / publish / mine / k60 lanes, none in the nav area). Brief re-read through the 11-29 15:00 raw-string note: no new coordinator finding for mp-nav (sweep index still build 8b103a0d8). `k60-states-r3.md` has no new `→ nav` rows. (34) is still open on the mp-roam side (`RoamFinishReportView.swift:337` unchanged).
Re-scan, MP query-scene edges without a row:
- Home 小程序码 scenes (MP `utils/game-door-entry.js`: `tp.` topic, `ac.` official activity, `sh.` shop profile, `tm.` / `th.` team invite incl. base64url → hex): `NativeNavigationContract.homeScenePath` (Core/NativeNavigationCompletion.swift:95-136) maps each to the same MP page as `consumeDoorScene` (pages/index/index.js:353-372); 32-hex door codes are row (20); `rc.` 招商码 is merchant (deferred-merchant). No change.
- `pages/shezhi/shezhi?scene=<id>` (shezhi.js:50) and `pages/roam/index?scene=roam-settings` (roam/index.js:989): no MP page links to either any more (only the registry and a comment reference them), so no edge is owed. In-app the roam settings sheet is `RoamSessionToolsSheetView` (mp-roam). No change.
Gates: docs only (no Swift change). Open rows in file order: (1) "漫游护照与工具" hub sheet (owner Q9, coordinator); (31) mark-read on open (governance decision, handed off); (34) → mp-roam. **Half done.** Run stopped.

## Run 11-30 ~04:xx UTC (hourly, A lane): merged combined-r7 (clean)
Fetched. The branch was at `origin/mp/r3-nav` fd5c5fb58; merged `origin/ui/combined-r7` (clean, 32 files from other lanes, none in the nav area). Brief re-read through the 11-29 15:00 raw-string note: no new coordinator finding for mp-nav (sweep index still build 8b103a0d8). `k60-states-r3.md` `→ nav` rows all done; no new ones. `mp-nav-b`: half done, nothing in progress. (34) still open on the mp-roam side.
Re-scan, chat system-card edges (MP `subpackageB/pages/im/chat/system-card-target.js` `genericActionInfo`): one target was still refused.

| Row | MP edge → native | before | after | status |
|---|---|---|---|---|
| (36) 聊天 system card / button → 我的优惠券 | MP `system-card-target.js:62` (`action === '/subpackageMember/coupon-wallet/index'` on a senderId 0 generic card) → chat `onCardTap` / `onCardBtn` navigateTo → Core/IMChatCardReport.swift `openURL`, Core/IMExpandedContracts.swift `IMCardAction.destination`, App/MessagingHistoryView.swift `answerCard` / `cardRouteDestination`, App/MessagingMessageDetailView.swift | recognized as `blockedCouponWallet` (an 11-27 "L5 money surface" refusal) and mapped to `.unsupported`, so the card's button was hidden: a coupon notice in 消息 had no way to the coupons it announced, although the wallet is a player page (`MPReviewedPageScreen` → `AccountCollectionCouponsView`, also reached from Roam and by link). It only lists the owner's own coupons; nothing is bought | `IMSystemCardTarget.Open.couponWallet` → new `IMCardDestination.couponWallet` → `MessagingCardRoute.couponWallet` push of the reviewed page `subpackageMember/coupon-wallet/index` above the chat (inline title, system back), and the same push from the message detail. Non-system senders stay `.unsupported` as in the MP. Tests: `IMExpandedTests.testSystemCardMiniProgramPagesOpen` (system → `.couponWallet`, sender 7 → `.unsupported`), `CloudL5IMSquareTests` renamed case, `Tests/ContractChecks/test_mp_nav_chat_coupon_wallet_card.py` (3). Level C. Not compiled here | fixed (not compiled here) |
Gates: scaffold ok, a11y 0 new, ratchet 46 / baseline 46 / new 0, design consistency PASS; new contract test 3 OK. Not compiled here. Open rows in file order: (1) "漫游护照与工具" hub sheet (owner Q9, coordinator); (31) mark-read on open (governance decision, handed off); (34) → mp-roam. **Half done.** Run stopped.

## Run 11-30 ~04:3x UTC (half-hourly, A lane): merged combined-r7 e9eee045a (clean)
Fetched. The branch was at `origin/mp/r3-nav` a4408479a; merged `origin/ui/combined-r7` e9eee045a (clean, 44 files: K60 Core contract tests and area-lane merges, none in the nav area). Brief re-read through the 11-29 15:00 raw-string note: no new coordinator finding for mp-nav (sweep index still build 8b103a0d8). `k60-states-r3.md` `→ nav` rows 137 / 190 / 191 / 358 / 458 / 469 all done; no new ones. (34) still open on the mp-roam side.
Re-scan, edges without a row:
- **Chat system-card targets, rest of `genericActionInfo`** (MP `subpackageB/pages/im/chat/system-card-target.js`): `activityNoticeUrl` (CLUB_CAMPAIGN / ACTIVITY_CANCELLED text notice → activity detail), the three `?id=` detail pages, the bare `bcId` broadcast card and `originalUrl` / `buttonUrl` (COMMUNITY_POST / TOPIC audit results, `action` must match) are all ported in `Core/IMChatCardReport.swift:67-110` and `Core/IMExpandedContracts.swift:153-170`; the coupon wallet was (36). No change.
- **§18 I referral `ref` on shared links** (MP `utils/commerce/referral.js`: activity detail.js:53 and topic index.js:2628 `sharePathPromise` add `&ref=<token>`; `capture` on landing, `claimAfterOrder` after 报名). `MiniProgramPageLink` rejects `ref` on `pages/activity/detail/index` / `pages/topic/index/index`, but no `ref` link reaches the app: the MP adds it only to WeChat mini-program cards (they open the MP), and the app's own shares use `PublicContentShareLink` or the referral landing `k=r&t=` (`PlayerJourneyShare.issued`, JREF-r11-1). `/api/marketing/attribution/claim` is a hidden money path (`G6CapabilitySource.hiddenPaths`). Accepting `ref` would only matter once claim is wired, which is the owner's money call. No change.
- Club share with `postId` (club/detail.js:3493, scroll to the post): handled (`NativeNavigationCompletion.swift:55` CLB-detail-30, `focusPostID`). No change.
Gates: docs only (no Swift change). Open rows in file order: (1) "漫游护照与工具" hub sheet (owner Q9, coordinator); (31) mark-read on open (governance decision, handed off); (34) → mp-roam. **Half done.** Run stopped.

## Run 11-30 ~05:xx UTC (hourly, A lane): merged combined-r7 9c68ef743 (clean)
Fetched. The branch was at `origin/mp/r3-nav` 081d3460a; merged `origin/ui/combined-r7` 9c68ef743 (clean, 30 files from other lanes, none in the nav area). Brief re-read through the 11-29 15:00 raw-string note: no new coordinator finding for mp-nav (sweep index still build 8b103a0d8). `k60-states-r3.md` `→ nav` rows 21 / 53 / 137 / 190 / 191 / 358 / 458 / 469 all done; no new ones. `mp-nav-b`: half done, nothing in progress. (34) still open on the mp-roam side (`RoamFinishReportView.swift:337` unchanged).
Re-scan, system entry points without a row:
- Spotlight (`CSSearchableItemActionType`), Home-screen quick actions (`UIApplicationShortcutItem`) and Handoff: none in the app and none in the MP, so no edge is owed (OWNER RULE: no sections the MP lacks). Universal links arrive only through `.onContinueUserActivity(NSUserActivityTypeBrowsingWeb)` (App/QuestifyApp.swift:922), rows (16) / (20) / (22). No change.
- Sign-in sheet legal links (App/LoginView.swift:299-324): 用户协议 / 隐私政策 push inside the sheet's stack to `SettingsLegalDocumentView` / `PrivacyProtectionView` (same as Settings), so no broken legal link (OWNER GOAL P1). No change.
Gates: docs only (no Swift change). Open rows in file order: (1) "漫游护照与工具" hub sheet (owner Q9, coordinator); (31) mark-read on open (governance decision, handed off); (34) → mp-roam. **Half done.** Run stopped.

## Run 11-30 ~06:xx UTC (half-hourly, A lane): merged combined-r7 04ed58d12 (clean)
Fetched. The branch was at `origin/mp/r3-nav` 603209e5c; merged `origin/ui/combined-r7` 04ed58d12 (clean, 60 files: K60 Core contract tests and other lanes; `App/RoamHomeTabsView.swift` one-line mp-roam change, not a nav edge). Brief re-read through the 11-29 15:00 raw-string note: no new coordinator finding for mp-nav (sweep index still build 8b103a0d8). `k60-states-r3.md` `→ nav` rows #358 / #458 / #469 done; no new ones. `mp-nav-b`: half done, nothing in progress. (34) still open on the mp-roam side.
Re-scan, MP leave-the-page APIs without a row:
- `wx.navigateToMiniProgram` / `openEmbeddedMiniProgram` / `navigateBackMiniProgram`: only named in the `utils/single-page-mode.js:16` guard list, no caller, so no edge is owed.
- `wx.makePhoneCall`, `wx.openSetting`, `wx.scanCode` callers outside merchant: rows (18), (19), (33) and the 11-29 scan note cover every one. No change.
Gates: docs only (no Swift change). Open rows in file order: (1) "漫游护照与工具" hub sheet (owner Q9, coordinator); (31) mark-read on open (governance decision, handed off); (34) → mp-roam. **Half done.** Run stopped.

## Run 11-30 ~05:1x UTC (hourly, A lane): merged combined-r7 f7a25b543 (clean)
Fetched. The branch was at `origin/mp/r3-nav` 95224e22d; merged `origin/ui/combined-r7` f7a25b543 (clean, 47 files from other lanes; `App/QuestifyApp.swift` change is the `orderTeamCreate` environment signature, not a nav edge). Brief re-read through the 11-29 15:00 raw-string note: no new coordinator finding for mp-nav (sweep index still build 8b103a0d8). `k60-states-r3.md` `→ nav` rows all done. `mp-nav-b`: half done, nothing in progress. (34) still open on the mp-roam side.
Picked up the ds-consistency run 100 hand-off "→ mp-nav `MessagingHistoryView:334`" (manual paging), which had no row here.

| Row | MP edge → native | before | after | status |
|---|---|---|---|---|
| (37) 聊天 › 加载更早消息 (ds-consistency run 100 → mp-nav) | MP `subpackageB/pages/im/chat/index.wxml:31-35`: `cy-inline-error` 更早消息没有加载 + 重试 → 正在加载更早消息 → tap row 加载更早消息 (`bindtap="loadMore"`, index.js:388); the `scroll-view` has no `bindscrolltoupper`, so the MP never auto-loads older messages → App/MessagingHistoryView.swift:322-345 | the gate's manual-paging rule assumes MP `onReachBottom` paging and counted the native tap row as a hit to burn down (baseline 1) | checked against the MP: the native tap row, `ChatHistoryLoading` and `ChatEarlierFailure` already match the MP's three states in order, and an `.onAppear` at the top of a short thread would chain-load. No Swift change; moved the file from the gate's `baseline` to `allowed` with the MP reason (`tools/design_consistency_baseline.json`), manual paging 3 → 2 (the two left are → mp-roam). Level B (chat), MP parity | done |

Gates: scaffold ok, a11y 0 new, ratchet new 0, design consistency PASS (manual paging 2, 217 allowed). No Swift change. Open rows in file order: (1) "漫游护照与工具" hub sheet (owner Q9, coordinator); (31) mark-read on open (governance decision, handed off); (34) → mp-roam. **Half done.** Run stopped.

## Run 11-30 ~06:3x UTC (half-hourly, A lane): merged combined-r7 f2dec317e (clean)
Fetched. The branch was at `origin/mp/r3-nav` fe49c0e26; merged `origin/ui/combined-r7` f2dec317e (clean, 77 files: K60 Core contract tests, club / activity / template lanes; none in the nav area). Brief re-read through the 11-29 15:00 raw-string note: no new coordinator finding for mp-nav (sweep index still build 8b103a0d8). (34) still open on the mp-roam side (`RoamFinishReportView.swift:337` unchanged).
Re-scan, MP deep-link edges without a row:
- MP `subpackageMember/components/cy/scene-deep-link` (the thin deep-link shell used only by `subpackageMember/coupon-wallet` and `subpackageRoam/poi-detail`): `closeRoot` does `navigateBack`, falling back to `reLaunch` 我的 (coupon wallet) / 玩 (poi). Native: the coupon-wallet link opens 我的优惠券 as a push (row (36)) and the poi link pushes `RoamPOIDetailHost` with system back only (row 147 / 11-28 16:xx), both inside the tab's `NavigationStack`, so Back always lands on a tab root and no fallback relaunch is owed. The shell's dirty-scene confirm has no counterpart because neither landed page edits anything. No change.
Gates: docs only (no Swift change). Open rows in file order: (1) "漫游护照与工具" hub sheet (owner Q9, coordinator); (31) mark-read on open (governance decision, handed off); (34) → mp-roam. **Half done.** Run stopped.
