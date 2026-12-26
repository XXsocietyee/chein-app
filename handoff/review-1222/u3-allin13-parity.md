# Parity: mini-program functions against the iOS app (u3-allin13, 12-26)

Report only; no app file is changed. App at `ui/u3-base35-1226` (5377a2a93). Mini-program and server: `XXsocietyee/chengyin@master`, `chengyinhub-xcx` (MP), `chengyinhub-admin` / `chengyinhub-system`. Approved HTML: `proto/studio-1221`. Release admission: `Core/ChinaReviewedRouteCapability.swift` (Cap) marks, grants and wired patterns, plus `Core/ReleaseReviewedRouteAdmission.swift` (RRA).

Pages: the ui-3 table (discover, messages, posts, channel, events, orders, wallet, themes). Closed list (passes for sale, AI, sounds, friends, voice/video/file messages, read marks, channel management, webhooks, sign-up lists) is never counted as missing; it is listed per area under "Closed on purpose". Open PRs up to #1564 were checked; items they already cover are listed per area, not ranked. Each item is counted once: a function seen from two pages points to the one row that ranks it.

Size: S under 50 lines, M under 200, L more. "Admitted" means the route is `.liveInProduction` in Cap, or in a Cap grant or RRA, with the line in the area table.

## Ranked across all areas (the 14 most useful)

Order: player impact first, then route already admitted in Release, then drawn in the approved HTML, then small size. Details, file and line in the area sections below.

| # | Area | Page | Function | App now | Route / Release | HTML | Size |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | events | activity-detail | Reviews: score, list, 写评价 | missing on the routed page `L11LiveDetailRoot` (`L11Checkout/Catalog.swift:115`); old `App/ActivityDetailView.swift` has it | `POST /api/comment/add`, `/api/comment/list`: admitted (Cap:1308-1311) | yes | M |
| 2 | posts | post-compose | 添加地点 and 关联活动 on a live post | sample only (`L06Messages/PostComposeSheet.swift:64,95`); Core already sends them (`Core/SquareWorkspaceService.swift:144-146`) | admitted | yes | M |
| 3 | posts | feed card, post-detail | 开始玩 / 试玩 on a post's theme card | card only opens topic-detail (`L01Frame/L01PostFeed.swift:1009-1030`, `L06Messages/PostViews.swift:1783`) | none needed | yes | S |
| 4 | themes | topic-detail | 开局前准备 from the server and safety pre-check before 开始游玩 | 3 fixed items and a 700 ms wait, nothing sent (`L17Topics/Topics.swift:3233-3240, 3318-3336`) | `GET /api/play/setup`, `POST /api/orient/safety/check`: admitted | yes | M |
| 5 | orders | order-detail | Invoice status, 发票号, 查看申请 | live order has no invoice status, so an issued invoice shows 去申请 (`L13Orders/OrderDetailView.swift:730, 770-799`) | registration info read already made: admitted (Cap:1852) | yes | M |
| 6 | events | activity-detail | Host row opens the host's profile or merchant | row has no action and no member id (`L11Checkout/L11LiveDetail.swift:644-655`) | admitted | yes | S |
| 7 | orders | order-detail | 叫上队友 + 仅邀请可加入 | UI there, live data sets `team: false` (`App/CheinDataL13OrdersLive.swift:636`) | `POST /api/team/create`: admitted (Cap:1926) | yes | S |
| 8 | orders | ticket-wallet | 我的队伍 row → team detail | live ticket sets `team: nil` (`App/CheinDataL13OrdersLive.swift:723`) | `/api/team/my`: admitted (Cap:1933) | yes | M |
| 9 | themes | topic-template-detail | 分享主题模板 | shown only with samples (`L17Topics/Templates.swift:1204-1206, 1250-1255`); link already built (`Core/PublicContentShareLink.swift:38`) | none needed | yes | S |
| 10 | channel | market, market-membership | Way in for a pass owner (我的 › 通行证 → orders, gifts, 兑换码) | 我的 row only while a pass is on sale (`L01Frame/L01MeLive.swift:32,263`); otherwise deep link only | admitted | no | S |
| 11 | events | official-detail | 赛事榜单, 活动奖励, 全城已点亮 | Core decodes them (`Core/OfficialEventContracts.swift:116,127,175`), the live model has no fields | `GET /api/official/events/{id}`: admitted | yes | M |
| 12 | themes | topic-detail | 参与品牌 / 合作伙伴, tap opens club or merchant | drawn only `if !liveMode` (`L17Topics/Topics.swift:1490`) | data in `/api/topic/info-to-user`: admitted | yes | M |
| 13 | channel | 消息 (channel tab) | Co-operation invitations (received, sent, open detail) | never read (`L01Frame/U3ChannelLiveData.swift:106-121`) | `POST /api/coop/list`: admitted | yes | M |
| 14 | posts | post-detail | 改编 / 用这个模板 on a template post | live card opens topic-detail only | `POST /api/template/topic-template/use`: admitted (Cap:1955); the same route is the themes row's named point, so build both on one client | yes | M |

Needs an owner decision, not a build: an owned pass bought in the mini-program is not shown as active in China, because `GET /api/platform-pass` is refused there without a US storefront (Cap:286-291; from code reading, no test). Also the im-list 消息请求 row (Messages rank 1, note below it).

Not reachable or not compared: `topic-tickets` (mini-program page deleted 12-17, see Themes); widgets-gallery and impact-memory have no mini-program functions. Old App views `App/ActivityDetailView.swift` and `App/OfficialEventDetailView.swift` already hold events ranks 1-5, but no tap path from the tab bar to them was proven.

## Areas

### Discover

Path notes:
- MP = `chengyin@master:chengyinhub-xcx`. HTML = `origin/proto/studio-1221` (f90cb11e), `proto/pages/home-search/*.js`.
- In the app, the 首页 tab root is `L01Frame/L01HomeA1.swift`, not `L02Discover/HomeFeed.swift`. `L02HomeFeed` is opened only from `SavedNotify.swift:1082`. So a home function that exists only in `HomeFeed.swift` is not on the tab players see.
- Page mapping, MP to app:
  - home-feed = `pages/index/index`
  - activity-list = `pages/activity/list/index`
  - search = `pages/search2/index`
  - search-results = `pages/search2/result/index`
  - search-map = `pages/searchmap/index`
  - square = `pages/square/detail/index`. In the app, a live post is handed to L06 `post-detail` (`Square.swift:416-420`).
  - my-likes = `pages/mylike/mylike`
  - merchant-intro = `pages/merchant/apply/index`, reached from MP `index.js:1182`
  - city-picker = the home city tap and the manual-city dropdown (`index.wxml:42,47`)
  - scan-entry = the MP home QR scenes (`index.js:533-600`, `utils/game-door-entry.js`)
- No MP page:
  - topic-list: the MP only has the reco rail, `index.wxml:88-103`.
  - notifications and notify-settings: MP `subpackageA/pages/infomation` is 「城瘾玩法」 (how to play), not notifications. Message lists are `subpackageB/pages/im/list`, which belongs to the inbox area. Push consent is WeChat subscribe (`utils/subscribe.js:13`). The marketing toggles are `pages/shezhi/marketing`, which is the settings area (`L15Account/MarketingScreen.swift`).

#### Missing (ranked)

| Rank | Page | Function | Mini-program | App | Way in | Server route | Release | HTML | Size |
|---|---|---|---|---|---|---|---|---|---|
| – | square → post-detail | Play card 改编 / 用这个模板 and 开始玩 / 去玩: see **Messages and posts** ranks 3 and 4 (same function, counted once) | | | | | | | |
| 3 | home-feed (首页 tab) | Tap a feed card's place to open the map / copy the address | `pages/index/index.wxml:252` (主题), `:289` (活动); `index.js:1941-1946` | missing on the tab root. The card is a single button (`L01Frame/L01HomeA1.swift:615-643`). `L02HomeFeed` has it (`L02Discover/HomeFeed.swift:968-976`) but is not the tab root | 首页 tab → 发现 → card | none: client map / copy | n/a | no: the place is a plain span (`zzz-a1-1219f.js:142`) | S (reuse `L02AddressPanel`) |
| 4 | my-likes | Share a saved 据点 (node) | `pages/mylike/mylike.wxml:47-52`; `mylike.js:753-756` (path `/subpackageRoam/poi-detail/index?poiId=`) | missing. `shareItem` returns nil for any kind except topic (`L02Discover/SavedNotify.swift:530-533`), so no 分享 is drawn on a node (`:479`) | Me → 设置 → 我的收藏 (`L15Account/SettingsScreen.swift:66`) → 据点 | none: client share | n/a | yes: `social.js:~105` `分享${'据点'}` | S (add `L02SavedShare.node`) |
| 5 | home-feed (首页 tab) | Christmas city chips open that city's own hunt | `index.wxml:216` → `index.js:1185-1188` (topic `9920001+100k`) | partial. All three chips open `xmas-intro` (`L01HomeA1.swift:539-540`). `HomeFeed.swift:716` does open `xmas-hunt` with `city`, but is not the tab root. Seasonal (12-20 to 12-26) | 首页 tab → 季节限定 | none (navigation) | n/a | yes: `zzz-a1-1219f.js:163` → `xmas-hunt {city}` | S |
| 6 | home-feed (首页 tab) | Launch splash ads with 跳过, then the Christmas popup 去看看 | `index.wxml:317-338`; `index.js:1200-1250` | missing on the tab root. `L01Frame` has no splash or promo (grep finds nothing). `HomeFeed.swift:92-93,244-286,369-375` has both, but is not the tab root. Seasonal | app launch → 首页 | none (static `homeXmas.ADS`, `index.js:393`) | n/a | yes: `zzz-a1-1219f.js:149-150` | M |
| 7 | activity-list | Share the 官方活动 list | `pages/activity/list/index.js:365-367` | missing: no share in `L02ActivityList` (`TopicActivity.swift:462-760`) | 首页 → 附近 › 官方活动 (`L01HomeA1.swift:460`) | none | n/a | no: the only share in `zzz-a1` is merchant-intro (`:267`) | S |

#### Has it

| Page | Function | app file:line |
|---|---|---|
| home-feed | City button, city sheet / full list | `L01HomeA1.swift:125`, `L01Home.swift:66` |
| home-feed | Location consent (agree / decline) | `L02Discover/HomeFeed.swift:1056-1090` (shared with city-picker) |
| home-feed | 开始探索 (signed out: 登录) | `L01HomeA1.swift:306-316` |
| home-feed | 我的票夹 | `L01HomeA1.swift:343-348` |
| home-feed | Avatar → 我的 (MP `goUser` switches tab) | 我的 tab (`CheinDesign/CheinComponents.swift:421`) |
| home-feed | 推荐主题 card → topic; 全部 → topic-list | `L01HomeA1.swift:362-363` |
| home-feed | 附近 nearby and upcoming → topic / activity; 官方活动 › | `L01HomeA1.swift:456-470` |
| home-feed | 发布城市主题 / 创建俱乐部 | `L01HomeA1.swift:567-577` |
| home-feed | 主题 / 活动 tabs, card open, load more, retry | `L01HomeA1.swift:599,615-651` |
| home-feed | Pull to refresh | `L01HomeA1.swift:74` |
| home-feed | 圣诞颂歌 season card | `L01HomeA1.swift:518` |
| home-feed | Inviter bind; door / tp / ac / sh / team / rc scenes | `App/AppSessionDoorEntry.swift:36-46`, `Core/NativeNavigationCompletion.swift:77-142`, `Core/DoorReferralService.swift:45,57` |
| home-feed | 搜索, 通知 (badge) | `L01HomeA1.swift:144,154` |
| topic-list | List, refresh, open topic | `TopicActivity.swift:10,124` |
| activity-list | Search box | `TopicActivity.swift:601-615` |
| activity-list | Tabs 进行中 / 即将上线 / 已结束 / 我的 | `TopicActivity.swift:523-526` |
| activity-list | 我发布的 (only when can-publish) / 邀约 | `TopicActivity.swift:626-632`, `App/CheinDataL02DiscoverLive.swift:95-98` |
| activity-list | Open event, refresh, sign-in state | `TopicActivity.swift:759,594,690` |
| search | Keyword submit | `Search.swift:159` |
| search | History and clear | `Search.swift:219-235,125` |
| search | Hot words | `Search.swift:100-103` |
| search | Categories (with retry) | `Search.swift:299-320` |
| search | 在地图上找 | `Search.swift:332` |
| search | Filter: date (today / tomorrow / range) | `Search.swift:1527,1580-1583` |
| search | Filter: price fields and slider | `Search.swift:1592-1606` |
| search | Filter: sort | `Search.swift:1541` |
| search | Filter: reset / search | `Search.swift:1617,1624` |
| search-results | Type tabs | `Search.swift:568-580` |
| search-results | Theme / event / template / post / club / merchant cards, with the merchant perk | `Search.swift:864-869,1057-1087` |
| search-results | 加载更多 / 重新搜索 | `Search.swift:839-842` |
| search-results | Unified search | `Core/MapSearchPlayerService.swift:182` |
| search-map | Keyword search | `L02SearchMapLive.swift:1170` |
| search-map | Filter, with merchant 品类 / 标签 / 角色 | `L02SearchMapLive.swift:547`, `Search.swift:1557-1570` |
| search-map | 搜索这片区域 | `L02SearchMapLive.swift:621` |
| search-map | Locate | `L02SearchMapLive.swift:699,1175` |
| search-map | Location permission → 设置 | `L02SearchMapLive.swift:1208` |
| search-map | Retry | `L02SearchMapLive.swift:591` |
| search-map | Result list, load more | `L02SearchMapLive.swift:853,895` |
| search-map | Address sheet | `L02SearchMapLive.swift:825` |
| search-map | Marker card → event / spot / linked theme | `L02SearchMapLive.swift:953-958` |
| city-picker | Current location, relocate, choose, permission state | `MapCity.swift:722,888,1248,803` |
| square / post-detail | Like, bookmark, share, author menu | `PostViews.swift:989,788,1038,1315` |
| square / post-detail | Comment like / reply / delete / report / follow | `PostViews.swift:1187,1208,1220,1158` |
| square / post-detail | Theme link | `PostViews.swift:1786` |
| square / post-detail | Photo viewer | `PostKit.swift:320` |
| my-likes | 帖文 / 主题 / 据点 tabs | `SavedNotify.swift:57` |
| my-likes | 推荐说明 | `SavedNotify.swift:118,137` |
| my-likes | 登录 | `SavedNotify.swift:171` |
| my-likes | Open post / topic / spot | `SavedNotify.swift:636,640` |
| my-likes | Post ⋯ 取消收藏 | `SavedNotify.swift:148,408` |
| my-likes | Topic share | `SavedNotify.swift:480` |
| my-likes | Unsave | `SavedNotify.swift:482` |
| my-likes | Refresh / retry | `SavedNotify.swift:102` |
| scan-entry | Camera / photo QR, links, MP paths, ticket and roam codes | `Scan.swift:81-117`, `Core/ScanPayload.swift:33-54`. Way in: Me tab (`L01Me.swift:44`) |

#### Closed on purpose
- merchant-intro four-step 申请入驻 form (MP `pages/merchant/apply`): owner decision 3. The app shows an intro that links to the mini-program (`G1CMerchantIntro.swift:10,18-20`). The intro is closed in the US market (`G1CMerchantIntro.swift:40-41`, QA-544). The home 成为商家 row is drawn only in preview (`L01HomeA1.swift:580`).
- square 关注 author / avatar pop 关注 (MP `square/detail/index.wxml:44`, `index.js:146,428`): "following is not in 1.0" (`Square.swift:499-501`). The friends area is closed.
- 创建俱乐部 on 首页 is behind the club-hosting flag `L01Live.clubHostingOpen` (`L01HomeA1.swift:572-574`). It is on purpose, not missing.
- Home page share (`index.js:1349`, the WeChat ··· 转发 menu): a WeChat-only system menu, not a page button. Not counted.

#### Already in open PRs
- No missing function above is in an open PR:
  - #1485 (discover: scanned ticket / roam codes, merchant-intro closed in the US) is already in the base: no commits ahead of `ui/u3-base35-1226`.
  - #1497 (home, city sheet) only restyles L01Home / L01HomeA1: heads, rows, city sheet layout.
  - #1554 (posts) has no 用这个模板 / 去玩 / topic-template/use lines.
  - #1442, #1464 and #1450 have no commits ahead of base.
- Not proven: whether the native scanner can read printed WeChat mini-program codes (wxacode scenes `tp.` / `ac.` / door). `ScanPayload.swift:20-23` routes only links and MP source paths. Door scenes are handled when they arrive as `/pages/index/index?scene=` (`NativeNavigationCompletion.swift:77`).

### Messages and posts

Base: `ui/u3-allin13-parity-1226` (= `ui/u3-base35-1226`). MP = `chengyinhub-xcx`. Server = `chengyinhub-admin/src/main/java/com/chengyinhub/web/controller/api/`.
Cap = `Core/ChinaReviewedRouteCapability.swift` (marks; `wiredPatterns` set starts at :2086, ends :2769). RRA = `Core/ReleaseReviewedRouteAdmission.swift`.
HTML = `git show origin/proto/studio-1221:proto/pages/channel/<file>.js`.

Before reading the tables, three facts about how the app is built:
- The live 消息 list is the channel tab (`CheinUI/Sources/L01Frame/U3ChannelLivePage.swift:389-420`, root at :624). `session.open("im-list")` switches to that tab (`CheinUI/Sources/L01Frame/Session.swift:376-390`). `IMListView` (L06) is used for `im-list` routes inside L06 only (`CheinUI/Sources/L06Messages/Catalog.swift:236`).
- In Release, L06 reads live data only for `im-list`, `im-new`, `im-chat`/`channel-chat` and `blocked-users` (`Catalog.swift:163-181`). `friend-profile`, `social-privacy`, `channel-create` and `im-requests` show "unavailable" or "missing" (`Catalog.swift:30-45,148-158`). A live author's profile opens `member-profile/<id>`, which is L15 `user-profile` (`App/QuestifyApp.swift:603`; `PostViews.swift:2096`; `L01PostFeed.swift:756-758`).
- The MP has no page for im-new, friend lists, blocked-users, social-privacy, channel-create or group chat. The MP shows no group chats on purpose (`subpackageB/pages/im/list/index.js:316`). Those app pages have no MP functions to compare.

#### 1. Missing (ranked)

| Rank | Page | Function | Mini-program | App | Way in | Server route | Release | HTML | Size |
|---|---|---|---|---|---|---|---|---|---|
| 1 | im-list | 消息请求 row: stranger DM requests kept out of the inbox in one counted row that opens the requests list | `subpackageB/pages/im/list/index.wxml:22-23`, `index.js:348` | missing on the live list. `U3ChannelLiveChat` has no request field (`U3ChannelLiveData.swift:40-45`); requests are mixed into the list (`U3ChannelLivePage.swift:390`, `App/CheinDataL06MessagesLive.swift:1758-1770`). `IMListView.swift:260-262` has the row, but the tab does not use that view. The data is already read: `isRequest` (`CheinDataL06MessagesLive.swift:238-239`) | Channel tab → 消息 | POST /api/im/conversations (`ApiImController.java:34,48`) | admitted (Cap :1439 `.liveInProduction`, wiredPatterns :2336) | no (`im-list.js` has no 消息请求) | M |
| 2 | post-compose | 添加地点 and 关联活动 sent with a live post | `pages/square/components/cy/post-compose/index.wxml:56,82-92`, `index.js:523,542,592-605` | missing: sample only. `showsExtras { samples }` (`PostComposeSheet.swift:95`); "previews only until the publish call sends them" (`PostComposeSheet.swift:64`). Core already sends `poiName` and `references` (`Core/SquareWorkspaceService.swift:76,144-146`) | 帖文 tab → 有什么新鲜事？ (`L01PostFeed.swift:582`) | POST /api/v1/community/posts (`ApiCommunityPostController.java:25,44`); GET /api/v1/community/reference-options/{type} (`:101`) | admitted (Cap :2041/:2750; RRA :249 ACTIVITY/POI reads) | yes (`post.js:159,178-179`; `threads.js:429`) | M |
| 3 | post feed card, post-detail | 开始玩 / 试玩 on a post's theme card goes straight to play | feed `components/cy/post-card/index.wxml:93`, `pages/talent/list/index.js:290-294`; detail `pages/square/detail/index.wxml:88`, `index.js:187-194` | missing for live posts. The feed card's live theme header only opens topic-detail; the comment says "the three sample actions have no live counterpart" (`L01PostFeed.swift:1009-1030`). Detail: `livePlayCard` opens topic-detail only (`PostViews.swift:1783-1786`) | 帖文 tab → card; 帖文 → post | none (moves to the play page) | n/a | yes (`threads.js:242` 试玩) | S |
| 4 | post-detail | 改编 on a template post: copy the template, then open the editor | `pages/square/detail/index.wxml:87`, `index.js:174-182` → `pages/square/utils/topic-template-remix.js:18,29` | missing for live posts (`L01PostFeed.swift:1009-1012`; no remix in `PostViews.swift`). The path is in Core already (`Core/PlayerContentMPContract.swift:72`) | 帖文 → post | POST /api/template/topic-template/use (`ApiTopicTemplateController.java:38,180`) | admitted (Cap :1955, wiredPatterns :2683) | yes (`threads.js:242` 改编) | M |
| 5 | im-chat | Check before the first DM to a stranger: 仅文字 · 不含链接 · N 字内 hint plus the max length, or a waiting/incoming state | `subpackageB/pages/im/chat/index.js:339-370`, `subpackageB/shared/utils/im-dm-request.js:21-30` | missing (no `dm/permission` anywhere in `Core/`, `App/`, `CheinUI/`). Send refusals are handled afterwards | Channel tab → 消息 → chat; profile → 私信 | POST /api/im/dm/permission (`ApiImController.java:335`) | not admitted (no Cap mark, not in RRA `signedInRawRoutes`) | no (`chat.js`) | M |
| 6 | im-chat | Several answer buttons on a system card (`genericButtons`, e.g. 我的优惠券, reject) | `subpackageB/pages/im/chat/index.wxml:139-141`, `index.js:1456-1461` | missing: a live card has one target only, from 4 kinds (`U3ChatLive.swift:80-85`; mapping at `CheinDataL06MessagesLive.swift:1646-1680`). Core reads buttons (`Core/IMChatCardReport.swift:87-88`); an older App view draws them (`App/MessagingHistoryView.swift:560`) | Channel tab → 消息 → 城瘾小助手 | none for the tap; click count POST /api/official/broadcast/{id}/click | admitted (RRA :133) | not proven (`discord.js:353` draws only one 查看详情) | M |
| – | im-list | Co-operation invitations, empty-state 去发现找人, 预测待答 entry: see **Channel and market** ranks 3, 8, 7 (the live 消息 list is the channel tab; counted once) | | | | | | | |

Not proven: the MP 城瘾小助手 notice text expands on tap (`im/chat/index.wxml:56`, `index.js:1382`). I found no expand action in `ChatLive.swift` / `U3ChatLive.swift`.

Note on rank 1: the requests page itself (`im-requests`) stays behind `U3ImRequestsCapability.messageRequests = CheinData.samplesAllowed` (`CheinUI/Sources/L06Messages/U3ImRequestsData.swift:13`, "no endpoint on master yet"), and the approved HTML does not draw the row. So rank 1 is not a small build under rule 4: the owner should decide whether `isRequest` from `/api/im/conversations` is enough to open it.

#### 2. Has it

| Page | Function | app file:line |
|---|---|---|
| im-list | swipe 标已读 / 免打扰·恢复提醒 / 删除 (with confirm) | `U3ChannelLivePage.swift:497-508,555-564`; `CheinDataL06MessagesLive.swift:1857-1905` |
| im-list | open chat | `U3ChannelLivePage.swift:532-535` |
| im-list | signed-out 登录后查看消息 + 登录 | `U3ChannelLivePage.swift:395-397` |
| im-list | load failed / refresh failed + 重试 | `U3ChannelLivePage.swift:463-480` |
| im-list | invite alerts (WeChat subscription) → system notification settings | `U3ChannelLivePage.swift:490` (消息通知设置) |
| im-requests | requests-only list (`requests=1`) | `IMListView.swift:41-46,253` (L06 route only) |
| im-requests / im-chat | 接受 / 拒绝 a message request | `CheinDataL06MessagesLive.swift:1066-1090`; `U3ChatLive.swift:260-266` |
| im-chat | send text | `CheinDataL06MessagesLive.swift:843` |
| im-chat | ＋ 图片 | `CheinDataL06MessagesLive.swift:1324` |
| im-chat | ＋ 路线 picker with search | `ChatLive.swift:667-687`; `CheinDataL06MessagesLive.swift:1347` |
| im-chat | resend a failed message | `ChatLive.swift:447`; `CheinDataL06MessagesLive.swift:864,1410` |
| im-chat | load older messages | `ChatLive.swift:70`; `CheinDataL06MessagesLive.swift:798` |
| im-chat | 举报这条消息 (long press) | `ChatView.swift:1381`; `ChatLive.swift:211-219` |
| im-chat | 举报对方 | `ChatLive.swift:153-155,494-503` |
| im-chat | 拉黑 / 解除拉黑 | `ChatLive.swift:157-160,479-489`; `CheinDataL06MessagesLive.swift:956` |
| im-chat | 隐藏会话 | `ChatLive.swift:163-165,508-514`; `CheinDataL06MessagesLive.swift:1092` |
| im-chat | 我的举报 entry + badge (system chat) | `ChatLive.swift:49`; `U3ChatLive.swift:581,1501` |
| im-chat | location card 导航过去 | `U3ChatLive.swift:78` |
| im-chat | route / signup card → theme or ticket wallet | `ChatLive.swift:250-255,262-272` |
| im-chat | review card 查看生成时记录 + retry | `U3ChatLive.swift:104,843`; `ChatLive.swift:549`; `CheinDataL06MessagesLive.swift:989` |
| im-chat | 查看当前原单 (reviewed post / theme) | `Core/IMExpandedContracts.swift:172`; `CheinDataL06MessagesLive.swift:1672-1678` |
| im-chat | official card click count | `CheinDataL06MessagesLive.swift:1146`; `ChatLive.swift:250,253` |
| friend-profile | follow / share / report / block (live, L15) | `CheinUI/Sources/L15Account/UserProfileScreen.swift:292,527,858-877` |
| friend-profile | 关注 / 粉丝 lists | `UserProfileScreen.swift:414-415` |
| post-detail | author follow | `PostViews.swift:1087-1094`; `CheinDataL06MessagesLive.swift:323` |
| post-detail | avatar → profile | `PostViews.swift:1319,2094-2100` |
| post-detail | ⋯ own post 编辑 / 删除 (confirm) | `PostViews.swift:2014-2030`; `CheinDataCommunityLive.swift:101` |
| post-detail | 举报 post | `PostViews.swift:791,1595-1597` |
| post-detail | like | `PostViews.swift:1118`; `CheinDataCommunityLive.swift:22` |
| post-detail | 收藏 | `PostViews.swift:788,1124`; `CheinDataL06MessagesLive.swift:305` |
| post-detail | share (MP WeChat share) | `PostViews.swift:124-134,1038-1044` |
| post-detail | picture viewer | `PostViews.swift:114,967` |
| post-detail | theme card → theme | `PostViews.swift:1783-1786` |
| post-detail | comment / reply / reply sheet 完成 | `CheinDataCommunityLive.swift:26,50`; `PostViews.swift:1249-1263` |
| post-detail | comment like / follow commenter | `CheinDataCommunityLive.swift:43`; `PostViews.swift:1170,1196` |
| post-detail | own comment delete (confirm) / others' report | `PostViews.swift:826,835-837`; `CheinDataCommunityLive.swift:61` |
| post-detail | more comments, retry | `PostViews.swift:498,522-524`; `CheinDataCommunityLive.swift:191` |
| post feed | open post / club post → club | `L01PostFeed.swift:1272-1279` |
| post feed | like (club + community) | `L01PostFeed.swift:1287-1304` |
| post feed | ＋ follow author | `L01PostFeed.swift:312-330` |
| post feed | 转发 / 撤销转发 (club post) | `L01PostFeed.swift:293-302,1161-1170` |
| post feed | author → profile | `L01PostFeed.swift:746-760` |
| post feed | theme header → theme | `L01PostFeed.swift:1023-1026` |
| post feed | share, pictures | `L01PostFeed.swift:1224,949` |
| post feed | error / signed-out / retry / empty | `L01PostFeed.swift:354-411` |
| post-compose | text, pictures (remove one), 草稿箱 (pick / delete), publish, edit | `PostComposeSheet.swift:299,546-553,150,1045,1088`; `CheinDataL06MessagesLive.swift:428,445,541` |
| post-compose | cancel with save-draft prompt | `PostComposeSheet.swift:100-142` |

#### 3. Closed on purpose
- Voice, video and file messages: plus menu and voice bar hidden (`CheinUI/Sources/L06Messages/L06UnservedGate.swift:7-18`). The MP chat has none either (`im/chat/index.js:1010-1016`: image, location, route only).
- Read marks: 已读 status and pill hidden (`L06UnservedGate.swift:20-33`). Mark-as-read on a row is kept (it is not a read mark).
- Friends: im-new 扫码添加好友 hidden (`L06UnservedGate.swift:40-46`). The MP has no friends page.
- Channel management: group-notice 编辑 → channel-info hidden (`L06UnservedGate.swift:35-38`). The MP has no group chats (`im/list/index.js:316`).
- AI: merchant NPC chat on a profile (`subpackageMember/components/cy/profile/index.wxml:16`, `index.js:2070`): AI is closed in 1.0.
- Blocking a member from their profile: the MP left it out on purpose (`subpackageMember/components/cy/profile/index.wxml:612-614`). The app has it (row above).
- Club-mode compose (作为公告发布, 带上一次游玩记录; `post-compose/index.wxml:92,96`) and 发到俱乐部 (sample only, `PostComposeSheet.swift:406`): these belong to the club pages, not this area.

#### 4. Already in open PRs
- Sending 位置 in a live chat: open in #1508 (`ui/u3-allin10-chatplace2-1226`, changes `ChatLive.swift`, `U3ChatLive.swift`, `CheinDataL06MessagesLive.swift`). MP `im/chat/index.js:1016-1050`.
- 消息 previews and server-named titles in English: open in #1558 (`IMListView.swift`, `IMListData.swift`). No new function.
- Channel-tab mute wording and VoiceOver: open in #1556 (`U3ChannelLivePage.swift`). No new function.
- Post re-read after a comment, no invented City Roam row, viewer zoom: open in #1554 (`PostViews.swift`, `PostKit.swift`). No new function.
- Chat keeps its place while older messages load: open in #1555. No new function.
- #1497 and #1543 change `L01PostFeed.swift` but do not touch the play card (diff grep for play/试玩/改编/topic/remix: nothing).

### Channel and market

Scope and mapping (CheinRoute.swift:213-233, Session.swift:376-390):
- `channel` = the app's 消息 list. `im-list` opens the channel tab with 消息 selected (Session.swift:383-390). Mini-program counterpart: `subpackageB/pages/im/list` (CheinRoute.swift:257). The club rail and club group chats have no mini-program counterpart, because the mini-program has no club chat (no `im/chat` link under pages/club).
- `impact-month` maps to `subpackageTools/monthly-recap` (CheinRoute.swift:233). `impact-memory` maps to `subpackageRoam/history` (CheinRoute.swift:229), but the mini-program has no 老城记忆 page (grep for 老城记忆 and 建筑年份 finds nothing). The roam-history functions (tools, sessions) belong to the app's roam-history page, not this area.
- `widgets-gallery`: the mini-program has no counterpart (grep for 小组件 and widget finds nothing in pages). Nothing to compare.
- market pages map to `subpackageMember/market/*` and `subpackagePass/reveal` (CheinRoute.swift:213-218).

Key finding: in the live app no tap leads to `market`, so a pass owner cannot reach their pass orders, gifts or 兑换码. The 我的 pass row shows only while the pass is on sale (L01MeLive.swift:32,263). TopicStart opens membership only for `getPass` (TopicStart.swift:51-52). The other ways in are a deep link (MPParityDeepLinkEntry.swift:497) and links inside L12 itself.

| Rank | Page | Function | Mini-program | App | Way in | Server route | Release | HTML | Size |
|---|---|---|---|---|---|---|---|---|---|
| 1 | market / market-membership | Way in for a pass owner: 我的 › 通行证 (and from there to 订单 and 礼品) | subpackageMember/components/cy/profile/index.wxml:242, index.js:2495 (goPasses → membership); passes/index.wxml:57 (pass orders) | missing: the 我的 row needs a pass on sale (L01MeLive.swift:32,263-272); the only other way in is a deep link (MPParityDeepLinkEntry.swift:497) | no page (Me tab has no row) | GET /api/platform-pass/orders, ApiPlatformPassController.java:78; GET /api/marketing/product/gifts/bought, gifts/received, ApiMarketingProductController.java:121,127 | admitted: order reads ChinaReviewedRouteCapability.swift:121-122, 664-669; gifts wired :771-772 | no (market's parent is 'me' in 00-r2-1219f.js:66, but no row is drawn) | S |
| 2 | market / market-membership | An owned pass (bought in the mini-program) shows as 已开通 with dates in China | passes/index.wxml:20 (member card), membership/index.wxml:24-27, index.js:107-147 (GET /api/platform-pass) | missing in China (by code reading, not proven by a test): the app reads it (CheinDataL12PassesLive.swift:60,156-162), but GET /api/platform-pass without `storefront` has no mark or grant and is refused (ChinaReviewedRouteCapability.swift:286-291: "China … stays refused"). Needs an owner decision: this conflicts with "owner may still see it" | no page (see rank 1) | GET /api/platform-pass, ApiPlatformPassController.java:45 | not admitted (no mark in marks :1085-2084; only the USA storefront read :288-292) | yes (zzz-r2-1219f.js:527,533 active pass stat and row) | S |
| 3 | channel | Collaboration invitations in 消息: received and sent rows with status; a tap opens the invitation | im/list/index.wxml:81-96 (rows for club hosts), 36-90 (merchant strip); index.js:208-216,255 (POST /api/coop/list), 311 (open invite-detail) | missing: the channel source reads only clubs and chats (U3ChannelLiveData.swift:106-121). The invite detail page already exists (MPReviewedPageScreen.swift:822) | 频道 (Shell.swift:367) › 消息 | POST /api/coop/list, ApiCoopController.java:1782 | admitted: .liveInProduction ChinaReviewedRouteCapability.swift:1338, wiredPatterns :2262 | yes (zz-messages.js:72-80,119-132,179,226-227) | M |
| 4 | market-gift | 查看 after claiming a gift opens that registration | gift/index.js:114 (registrationId), 131-133 (orderinfo?id=) | missing: it opens the whole participation-list (GiftScreen.swift:208-210); `L12LiveClaim.claimed` carries no id (L12PassesData.swift:242-243) | gift link › 领取 › 查看 | POST /api/marketing/product/gifts/claim, ApiMarketingProductController.java:115 | admitted: memberGiftClaimOwnerGrant ChinaReviewedRouteCapability.swift:233-235 | no (zzz-r2-1219f.js:684 → market-pass-order) | S |
| 5 | market-gift | 去玩 after a code that unlocks one topic opens that topic | gift/index.js:89 (topicIds), 126-129 | missing: always opens market-library (GiftScreen.swift:206-207) | 兑换码 › 兑换 › 去玩 (but see rank 1 for reaching 兑换码) | POST /api/channel/redeem, ApiChannelRedemptionController.java:48 | admitted: ChinaReviewedRouteCapability.swift:657 | no (market.js:226 → market-library) | S |
| 6 | market-membership | Themes this pass covers: 已为你解锁 sheet, 免费玩 tiles that open a topic, 全部主题, 开始游玩 | membership/index.wxml:24,39,85-101,111-116; index.js:149-165,282-286 (GET /api/platform-pass/library) | missing: only a 可玩主题 row that opens the public catalog (MembershipScreen.swift:211-212) | no page (see rank 1) | GET /api/platform-pass/library, ApiPlatformPassController.java:62 | not admitted (no mark; listed in server-routes-master.json:233) | no (zzz-r2-1219f.js:645, rows only) | M |
| 7 | channel | 预测待答 row (merchant view) opens the prediction inbox | im/list/index.wxml:19-20; index.js:351,354-378 | missing on 消息. The page exists (MPReviewedPageScreen.swift:787) | 频道 › 消息 (merchant) | POST /api/merchant/access/me, ApiMerchantOperatorController.java:44 | admitted: ReleaseReviewedRouteAdmission.swift:47; predict inbox .liveInProduction ChinaReviewedRouteCapability.swift:1665 | old im-list.js:70 only (as a toast "预测待答在主办工具里"); current zz-messages.js no | S |
| 8 | channel | Empty 消息: 去发现找人 button | im/list/index.wxml:107-111; index.js:392-397 | missing: the empty box has no action (U3ChannelLivePage.swift:406-408) | 频道 › 消息 (empty) | none (navigation only) | n/a | old im-list.js:74 yes; current zz-messages.js:165 no | S |
| 9 | market-membership | 订单, 礼品, 兑换码 and 须知 links on the pass page | membership/index.wxml:75-80, 135-205 (sheets), index.js:173-184,266-271 | missing on membership. They exist only as market tabs (MarketScreen.swift:52,275-277, 290-291), which have no way in (rank 1) | membership | GET /api/platform-pass/orders (as rank 1); GET /api/channel/redeem/status, ApiChannelRedemptionController.java:40 | admitted (:121-122, :658) | no (zzz-r2-1219f.js:630-650 has none) | S |

#### Has it
| Page | Function | app file:line |
|---|---|---|
| channel | Open a chat from a row | U3ChannelLivePage.swift:429,527-529 |
| channel | Swipe: mark read, mute or unmute, delete (with confirm) | U3ChannelLivePage.swift:497-505,558-564 |
| channel | Long-press menu with the same actions | U3ChannelLivePage.swift:510-517 |
| channel | Sign in when signed out | U3ChannelLivePage.swift:394-396 |
| channel | Load error with retry | U3ChannelLivePage.swift:398,460-466 |
| channel | Pull to refresh | U3ChannelLivePage.swift:422 |
| channel | Mark all read, notification settings, blocked list | U3ChannelLivePage.swift:489-491 |
| channel | Write a new message (im-new) | U3ChannelLivePage.swift:394 |
| channel | Search messages | U3ChannelLivePage.swift:400 |
| channel | Muted rows left out of the unread count | U3ChannelLiveData.swift:159-160 |
| market | 积分 balance opens the points log | MarketScreen.swift:117-121 |
| market | Tabs (passes, 我的订单, 礼品) | MarketScreen.swift:52 |
| market | Held pass row opens membership | MarketScreen.swift:241-246 |
| market | 游戏主题库 row | MarketScreen.swift:273-274 |
| market | 兑换码 row and nav button (hidden when the server turns redeeming off) | MarketScreen.swift:34,275-277 |
| market | Pass order rows open the order; other orders are plain rows | MarketScreen.swift:287-293 |
| market | Gifts I sent and gifts I received | MarketScreen.swift:343-360 |
| market | Error retry, sign in, pull to refresh | MarketScreen.swift:44,63,213-214 |
| market-pass | Product facts; included topics open topic-detail | PassScreen.swift:85-89 |
| market-pass-order | Copy order number | OrderScreen.swift:240 |
| market-pass-order | Refund progress, amount and time, reason it was declined | OrderScreen.swift:185-220 |
| market-pass-order | 申请复核 (contact support) | OrderScreen.swift:243-245,265-267 |
| market-pass-order | Missing order (back to market), retry | OrderScreen.swift:82,95 |
| market-membership | Active pass: days left, valid until, 可玩主题 opens the library | MembershipScreen.swift:189-212,252-261 |
| market-membership | Merchant page with 了解商家 | MembershipScreen.swift:119-124 |
| market-library | Kind tabs (全部 / city / free) | LibraryScreen.swift:58 |
| market-library | Open a topic, retry, pull to refresh | LibraryScreen.swift:51,107,127 |
| market-gift | Claim a gift | GiftScreen.swift:234-235 |
| market-gift | Enter a code and redeem | GiftScreen.swift:129-133,217-219 |
| market-gift | Missing link state, failed state, back | GiftScreen.swift:54,67 |
| pass-reveal | Skip, start, open the library | RevealScreen.swift:63,184-185 |
| impact-month | Month numbers; 路线 opens roam-history | L01ImpactMonthLive.swift:31-35 |
| impact-month | 完整月度数据 opens tools-monthly-recap | L01ImpactMonthLive.swift:41 |
| tools-monthly-recap (from impact-month) | Previous and next month | L04Passport/ToolsPages.swift:188,200 |
| tools-monthly-recap | Kind chips (路线 / 首次地点 / 城市签) | ToolsPages.swift:265-270 |
| tools-monthly-recap | Tap a week bar | ToolsPages.swift:296-303 |
| tools-monthly-recap | Load the next page | ToolsPages.swift:113-122 |
| impact-month | Error retry, sign in, pull to refresh | ImpactSafety.swift:605-619,627 |

#### Closed on purpose
- channel, 收件箱 / 发件箱 tabs (im/list/index.wxml:11, index.js:331-334): owner 12-12 chose one 消息 list with no tabs (approved zz-messages.js:1-8).
- channel, 邀约提醒 switch (im/list/index.wxml:44, index.js:300): a WeChat subscribe message with no iOS equivalent. The app has notification settings instead (U3ChannelLivePage.swift:490).
- channel, 消息请求 row and the requests view (im/list/index.wxml:22-23, index.js:345-348): behind a flag, `U3ImRequestsCapability.messageRequests = CheinData.samplesAllowed` (L06Messages/U3ImRequestsData.swift:13; U3ImRequests.swift:12). Request chats stay in the list, and 接受 / 拒绝 work inside the chat (App/CheinDataL06MessagesLive.swift:1064-1078).
- channel, voice channels, making channels, server settings, people online, server search: channel management (U3ChannelLivePage.swift:6-8).
- market, on-sale products on the passes tab (passes/index.wxml:26 openProduct) and the store card on the clubs tab (pages/talent/list/index.js:158-165): passes are not sold ("v1 has no in-app purchase", MarketScreen.swift:139-149).
- market-pass, 购买 / 登录购买 / checkout / retry quote / buy for a friend / unlock (pass/index.wxml:26,40-46,53): no passes sold on iOS (App/CheinDataL12PassesLive.swift:110-116, MPCommerceGate).
- market-membership, plans, agree, 开通 / 续 N 天 (membership/index.wxml:63,68,71-72,130-131): sale closed. The pass is sold through Apple in the US only (MembershipScreen.swift:150-152; CheinDataL12PassesLive.swift:153-158).
- market-pass-order, 继续付款 / 取消订单 / 申请退款 (pass-order/index.wxml:36-41): order writes are always off in Release (Core/PlatformPass.swift:27-38; ChinaReviewedRouteCapability.swift:974-985). The app draws them in samples only (OrderScreen.swift:255,276,286, `feed == nil`).

#### Already in open PRs
- open in #1556: channel English and VoiceOver labels (L01Channel.swift, U3ChannelLivePage.swift). No new function, and it does not cover any missing row above.
- open in #1479: the impact-month day chart is hidden while the month is only partly read (L01ImpactMonthLive.swift). It does not cover any missing row above.
- open in #1560: participation and pass pages in the wallet (ParticipationDetailScreen.swift, CheinDataL12PassesLive.swift, 3 lines). It adds no way in to market (rank 1 is still open).
- open in #1457: event place time on pass pages. No function change.

### Events

Abbreviations used below. MP = `chengyinhub-xcx`. SPAD = `subpackageMember/components/cy/scene-play-activity-detail` (pages/activity/detail/index.wxml:9 hands the whole page to it). BM = `pages/activity/baoming/baoming`. OD = `pages/activity/official-detail/index`. EA = `pages/activity/components/event-attendance/index`. Capability = `Core/ChinaReviewedRouteCapability.swift`.

Which page counts as the app's page: Release opens `activity-detail` and `official-detail` in `L11LiveDetailRoot`, because `L11LiveDetailRoute.isLive` is true there (CheinUI/Sources/L11Checkout/Catalog.swift:112-115). You get there from the CheinUI tab shell: `CheinAppRoot` (App/QuestifyApp.swift:367-376), then a Discover card (CheinUI/Sources/L02Discover/L02DiscoverData.swift:460), search (L02SearchMapLive.swift:1018) or an official event (L02Discover/TopicActivity.swift:759, L03RoamLive/RoamSessionView.swift:449). The older `App/ActivityDetailView.swift` and `App/OfficialEventDetailView.swift` already have several of the missing functions. I could not prove that the tab shell reaches them (they are built from SessionHomeFeedView, MPReviewedPageScreen and similar). In the table they are listed as "old view has it" so the code can be reused, not as "has it".

#### Missing (ranked)

| Rank | Page | Function | Mini-program | App | Way in | Server route | Release | HTML | Size |
|---|---|---|---|---|---|---|---|---|---|
| 1 | activity-detail | Reviews: score, review list, **写评价** (stars, text, up to 9 photos, 发布评价, retry) | SPAD/index.wxml:105-118, 133-145; index.js:583-665 (`POST /api/comment/add` js:637) | missing on the routed page. `L11LiveActivity` has only `rating`/`reviewCount` (CheinUI/Sources/L11Checkout/L11CheckoutData.swift:127-128), and the body draws only a 评分 stat (L11LiveDetail.swift:682). Old view has it: App/ActivityDetailView.swift:533-546, composer :334-335 | Discover › activity card › activity-detail | `POST /api/comment/add` ApiCommentController.java:52+107; list comes in `POST /api/activity/info` ApiActivityController.java:71+1360 | admitted: mark .liveInProduction Capability:1308, wiredPatterns :2222 (admitsChinaProductionCall :73) | yes, ticketing-a/zzz-r2-1219f.js:117-120, 142-146 | M (inject the existing `ContextualReviewComposer` through `L11CheckoutData`, as `registration(activityID:)` does) |
| 2 | official-detail | 赛事榜单 (leaderboard, my rank chip), 活动奖励 (rewards list), 全城已点亮 (collective progress) | OD/index.wxml:143-180; index.js:364-390, 475-484 | missing on the routed page. `L11LiveOfficialEvent` has no board, reward or collective field (L11CheckoutData.swift:242-263). Core already decodes them (Core/OfficialEventContracts.swift:116, 127, 175-184). Old view has them: App/OfficialEventDetailView.swift:125-163, 362-364 | Discover › 官方活动 › official-detail; Roam › 活动页 | `GET /api/official/events/{id}` ApiOfficialEventController.java:59+175 | admitted: Capability:1711, wired :2491 | yes, zzz-r2-1219f.js:245 (榜单), :246 (奖励), :250 (全城点亮) | M |
| 3 | activity-detail | Host row opens the host's profile (主理人 → user page, 商家 → merchant) | SPAD/index.wxml:46-51, js:447-450 | missing: the host row has `chevron: false` and no action, and `host` is only a name with no member id (L11LiveDetail.swift:644-655; L11CheckoutData.swift:130). Old view has it: App/ActivityDetailView.swift:498-505, 794 | Discover › activity card › activity-detail | none new (`collaboratorsList[0].memberId` from `POST /api/activity/info`, ApiActivityController.java:1360) | admitted: Capability:1092, wired :2090 | yes, zzz-r2-1219f.js:105 (friend-profile / merchant-intro) | S |
| 4 | activity-detail | 关联玩法模板 list, a tap opens the template | SPAD/index.wxml:63-76, js:452-455 | missing: no template field on `L11LiveActivity` (L11CheckoutData.swift:112-135). Old view has it: App/ActivityDetailView.swift:510-513. Target page exists: L17Topics/Catalog.swift:34 `template-detail` | Discover › activity card › activity-detail | none new (`memberTemplateList` in `POST /api/activity/info`) | admitted (as rank 3) | yes, zzz-r2-1219f.js:107 | S-M |
| 5 | activity-detail | Cancelled event: **查看我的订单** / 退款进度 (cancellation reason, refund progress in the order) | SPAD/index.wxml:5-6, 24-28; js:436-441 | missing: the cancelled state offers only 看看其他活动 (L11LiveDetail.swift:365-373). The loaded-cancelled row has no reason and no order link (:626-629). Old view has the reason line: App/ActivityDetailView.swift:470-482 | activity-detail (cancelled) | none new | n/a (navigation only) | yes, zzz-r2-1219f.js:94 (退款进度 → order-detail) | S |
| 6 | activity-detail | Ticket card details: ticket description and per-ticket 报名截止 | SPAD/index.wxml:86-89 | missing: `L11LiveTicket` has no description or deadline field (L11CheckoutData.swift:94-106); meta is only when / left / closed (L11LiveDetail.swift:718-725). The checkout shows 截止日期 (RegistrationSheetView) | activity-detail | none new | admitted (as rank 3) | yes, zzz-r2-1219f.js:99 (报名截止 under the date) | S |
| 7 | checkout-success | After sign-up: opt-in **接收该商家站内活动消息** in the result sheet (with save, error and retry states) | BM.wxml:403-406; BM.js:1504-1550; pages/activity/shared/utils/marketing-consent-entry.js:52-100 | missing: Core has `loadMarketingConsentOffer` / `submitMarketingConsent` (Core/MPGap/PlayerContent/PlayerContentRound4Models.swift:156-180), but nothing in App or CheinUI calls them (grep: no caller). Settings › marketing has the general switch (App/AccountComplianceViews.swift:1052) | checkout › pay › result | `GET`/`POST /api/merchant/crm/marketing-consents` ApiMerchantCrmController.java:56, 65 | admitted: Capability:1618, wired :2430. Not a money write | no (checkout-success in zzz-r2-1219f.js:447-480 draws no consent) | S-M |
| 8 | official-organizer | 扫描候选码 (camera scan fills the check-in code, then 核验到场签到) | EA/index.wxml:22; EA/index.js:165-168 | missing on the live console: only a text field and 核验 (L11OfficialOps.swift:1874-1880). The sample page draws it (:1266, :1319 `scan-entry`) | Discover › 官方活动 › 我发布的 › 主办控制台 (TopicActivity.swift:630) | none (camera on device; verify uses the existing command) | n/a | yes, zzz-r2-1219f.js:813 | S-M |
| 9 | official-mine | 安全恢复原投递 (resend a notice to its original recipients, with confirm and error line) | official-mine/index.wxml:30-31; index.js:186-201 | missing on the live page: the live notice card has only 全部触达数据 (L11OfficialOps.swift:851-877). The sample draws it (:976-1004). Old view: App/OfficialPrivateViews.swift:160-240; contract Core/PlayerContentMPContract.swift:456 | Discover › 官方活动 › 我发布的 (TopicActivity.swift:630, 721) | `POST /api/official/broadcast/{id}/recover` ApiOfficialEventController.java:463; master list Tests/ContractChecks/server-routes-master.json:1202 | **not admitted**: no mark and no grant in Capability (grep finds no `broadcast/{}/recover`), so admitsChinaProductionCall returns false | yes, zzz-r2-1219f.js:~770 (`c.recover` row 安全恢复原投递) | M (route review + write + confirm) |

#### Has it

| Page | Function | app file:line |
|---|---|---|
| activity-detail | load / error / retry / missing-param / not found | L11LiveDetail.swift:310-363 |
| activity-detail | club gate → 查看俱乐部 | L11LiveDetail.swift:374-392 |
| activity-detail | meeting point opens map sheet (Apple / Amap / Tencent / copy) | L11LiveDetail.swift:191-195, 700-705 |
| activity-detail | 主题路线 → topic-detail | L11LiveDetail.swift:218-221, 708-713 |
| activity-detail | share / copy link / report | L11LiveShare.swift:35-38, 201-214; L11LiveDetail.swift:187-188 |
| activity-detail | 立即报名 → sign-up (sign in first when signed out) | L11LiveDetail.swift:502-514 |
| activity-detail | sold out → waitlist entry | L11LiveDetail.swift:516-523 |
| activity-detail | signed up → 查看报名 (MP goPlay → my sign-ups) | L11LiveDetail.swift:525-527 |
| activity-detail | host 取消活动并退款: preview count, reason, confirm, retry | L11LiveHostCancel.swift:81-152; App/CheinDataL11CheckoutLive.swift:86-101 |
| activity-detail | disabled reason on the button (closed, full, ended) | L11LiveDetail.swift:537-550 |
| checkout | 你已报名 → 查看我的报名 | App/RegistrationSheetView.swift:515-518 |
| participant-pick | choose, add, manage participant; load error and retry | App/RegistrationSheetView.swift:403-441, 1166-1177 |
| checkout | club gate, activity load error | App/RegistrationSheetView.swift:2053-2162 |
| checkout | session meeting point (opens it) | App/RegistrationSheetView.swift:524-541 |
| checkout | switch ticket (选择票种) | App/RegistrationSheetView.swift:377, 1476 |
| checkout | 儿童年龄 (family ticket) | App/RegistrationSheetView.swift:1518 |
| checkout | promo catalog, 完局奖励 | App/RegistrationSheetView.swift:238-251 |
| checkout | club member benefit row | App/RegistrationSheetView.swift:1745-1747 |
| checkout | promotion rows, list price, 通行证 row | App/RegistrationSheetView.swift:1749-1760, 1294 |
| checkout | points deduction toggle | App/RegistrationSheetView.swift:1789, 1856 |
| checkout | 包含内容 (delivery rows) | App/RegistrationSheetView.swift:241, 1292-1295 |
| checkout | 退款规则 tiers | App/RegistrationSheetView.swift:1895-1904 |
| checkout | 主持预约: status, 撤销申请, 请求主持 | App/RegistrationSheetView.swift:1532-1579 |
| checkout | waitlist: join / rejoin / leave / give up / refresh / view order | App/RegistrationSheetView.swift:1570-1674; RegistrationWaitlistOrderSheet.swift |
| checkout | 优惠码 apply / clear / error | App/RegistrationSheetView.swift:281-282, 1800, 1937 |
| checkout | 同意提供给主办方 consent (never pre-checked) | App/RegistrationSheetView.swift:1007 |
| checkout | 商家暂停营业 line | App/RegistrationSheetView.swift:958-964 |
| checkout | pay / submit error / 重新提交 / quote retry | App/RegistrationSheetView.swift:1021-1123, 1391; RegistrationPaySection.swift |
| checkout-success | result → order detail | App/RegistrationSheetView.swift:24-32, 2417 |
| official-detail | free sign-up command, kept-request recovery (query / retry / cancel / ack), copy request id | App/CheinDataL11CheckoutLive.swift:169-174, 586-768, 844-891 |
| official-detail | 安全须知 consent | App/CheinDataL11CheckoutLive.swift:924-927 |
| official-detail | task tap (verify arrival / bound theme / auto-sync) | L11LiveDetail.swift:460-472, 833-845 |
| official-detail | dock next step 去漫游 / 去点亮 / 绑定主题 | L11LiveDetail.swift:433-485 |
| official-detail | 主办控制台 entry after publish-check | L11LiveDetail.swift:137-157, 812-819 |
| official-detail | attendance: meeting point navigate, call host, claim / show / rotate check-in code | L11LiveDetail.swift:959-1183 |
| official-detail | share card | L11LiveShare.swift:22 |
| official-inbox | list, accept / decline / withdraw, confirm, retry, organizer hand-over note | L11OfficialOps.swift:433-660; OfficialOpsLive.swift:28-30 |
| official-mine | events → official-detail, organizer entry, notice reach stats | L11OfficialOps.swift:812-829, 851-900 |
| official-organizer | publish check + 发布活动, pause (presets + note), resume, result + 知道了 | L11OfficialOps.swift:1640-1760 (live part from :1560) |
| official-organizer | command recovery: query / retry / cancel / copy request id | L11OfficialOps.swift:1826-1841, 1999-2005 |
| official-organizer | contacts and check-in config (12 fields, public confirm, save), call duty phones, verify code | L11OfficialOps.swift:1854-1912 |

#### Closed on purpose

- Sign-up avatar list on activity-detail (SPAD/index.wxml:54-61) and per-ticket lineup (cmsRegistrationList, :90-96): sign-up lists are on the closed list.
- official-detail 去探索 · 完成任务 (OD js:491-495, 620-640, `POST /api/official/events/{id}/complete`): the app shows no button because the server refuses every call (App/CheinDataL11CheckoutLive.swift:406-407).
- official-detail recruitment-ops fragments (CL6 co-organizer slot, OD wxml:186-189): the MP itself does not render it.

#### Already in open PRs (related, none adds a missing function above)

- #1563 ui/u3-allin13-signup-1226: ticket and amount rows stack at AX5 (RegistrationSheetView, LiveCheckoutKit). Layout only.
- #1559 ui/u3-allin13-eventops-1226: organizer pages in English and at the largest text (L11OfficialOps, OfficialOpsLive). No scan, no recover.
- #1437 / #1475 / #1452 / #1453 / #1467: diff against base is empty (already in base).

### Orders and wallet

Paths: MP = `chengyinhub-xcx/subpackageMember/`. MPC = `MP components/cy/` (order list and detail live in components: `scene-member-order-history`, `scene-member-order-detail`). Server = `chengyinhub-admin/src/main/java/com/chengyinhub/web/controller/api/`. Cap = `Core/ChinaReviewedRouteCapability.swift` (marks start at 1085, `wiredPatterns` 2086–2777; a route in `wiredPatterns` is admitted by `admitsChinaProductionCall` line 73). HTML = `origin/proto/studio-1221:proto/pages/…`.
Ways in: order pages = 我的 tab › 订单 全部 (`CheinUI/Sources/L01Frame/L01Me.swift:175`) › row. Ticket wallet = 我的 tab › 票夹 (`L01Me.swift:82`). Participation = game finish › 我的记录 (`L19Games/L19FinishRecord.swift:464`) or checkout (`L11Checkout/CheckoutView.swift:147`).

#### Missing (ranked)

| Rank | Page | Function | Mini-program | App | Way in | Server route | Release | HTML | Size |
|---|---|---|---|---|---|---|---|---|---|
| 1 | order-detail | 叫上队友 + 仅邀请可加入 (team up from a paid activity order) | MPC scene-member-order-detail/index.wxml:145,147; index.js:570-595 (`/api/team/create` via subpackageMember/utils/team-up.js:24) | Missing live. The UI is there (OrderDetailView.swift:620-646, Screen.swift:695-706 → `team-create`), but the live map hard-codes `team: false` (App/CheinDataL13OrdersLive.swift:636). `ProfileOrder.teamOpen` is already decoded (Core/ProfileContracts.swift:352) | 我的 › 订单 › order | POST /api/team/create, ApiPlayTeamController.java:33 (`/api/team`) + :67 | admitted (Cap:1926 `.liveInProduction`, wiredPatterns Cap:2658) | yes, ticketing-b/zzz-r2-1219f.js:242 | S |
| 2 | order-detail | Invoice status from the server, 发票号 and 查看申请 → invoice-detail | MPC scene-member-order-detail/index.wxml:221-233; index.js:421-455 (uses `info.invoiceStatus` / `invoiceApplicationId` / `invoiceNo`) | Missing live. `order.invoice` is never set by the live map (no invoice field in App/CheinDataL13OrdersLive.swift:585-645), so live always shows 去申请 (OrderDetailView.swift:730, 738-741), even for an issued invoice. The 发票号 / 查看申请 rows are samples only (`sampleRows`, OrderDetailView.swift:770-799). The fields are decoded (Core/ProfileContracts.swift:132-133, 159) | 我的 › 订单 › order | POST /api/registration/info, ApiRegistrationController.java:451 (read already used) | admitted (Cap:1852, wiredPatterns Cap:2612) | yes, ticketing-b/zzz-r2-1219f.js:257-259 | M |
| 3 | ticket-wallet | 我的队伍 row on the current ticket → team detail | MP signup/index.wxml:151; index.js:566 (`/api/team/my`), :608-611 | Missing live. The row exists (TicketViews.swift:762-775), but the live ticket map sets `team: nil` (App/CheinDataL13OrdersLive.swift:723) and no `/api/team/my` read exists in L13 (grep: none in App/CheinDataL13OrdersLive.swift) | 我的 › 票夹 | POST /api/team/my, ApiPlayTeamController.java:274 | admitted (Cap:1933, wiredPatterns Cap:2665) | yes, ticketing-b/zzz-r2-1219f.js:395 | M |
| 4 | participation-detail | 本次定向成绩 link → orient-score (topicId, activityId) | MP components/scene-member-participation-detail/index.wxml:70; index.js:187-199, 377 | Missing live. Samples only (`if feed == nil`, ParticipationDetailScreen.swift:303-311). Live shows only the character card (:327-335) | game finish › 我的记录 › record | no new route (navigation; App/OrientScoreView.swift:827 takes topicId/activityId) | n/a (no new call) | yes, ticketing-a/zzz-r2-1219f.js:865 | S |
| 5 | order-detail | 关注主办俱乐部 (follow the organiser) on a finished order | MPC scene-member-order-detail/index.wxml:317; index.js:878-903 | Missing live: "Live: no follow write here" (OrderDetailView.swift:921-922). Samples only | 我的 › 订单 › finished order | POST /api/user/follow/action, ApiUmsMemberController.java:943 | admitted (Cap:2015, wiredPatterns Cap:2725) | r2 does not draw it (zzz-r2-1219f.js:261 shows the next-time list only). The older ticketing-b/orders.js:383 draws 关注主办 | S |
| 6 | order-detail | 商家消息 opt-in (接收「商家」的活动消息), with 重试 | MPC scene-member-order-detail/index.wxml:166-179; index.js:469-541; shared/utils/marketing-consent-entry.js:7,30 | Missing live: `session.data == nil` only. "#607: live has no merchant-message consent read or write" (OrderDetailView.swift:653-656) | 我的 › 订单 › paid order | GET + POST /api/merchant/crm/marketing-consents, ApiMerchantCrmController.java:56, :65 | admitted (Cap:1618, wiredPatterns Cap:2430) | yes, ticketing-b/zzz-r2-1219f.js:248 | M |
| 7 | participation-detail | 去修改 on a sign-up the host sent back (需修改) → topic merchant apply mode=1 | MP components/scene-member-participation-detail/index.wxml:136; index.js:464, 673 | Missing live: the live state is only completed / cancel / normal (ParticipationDetailScreen.swift:77), so `modify` (:287, :447-451) is samples only. Not proven that the L12 live feed carries `displayStatus` | 我的记录 › record | none (navigation to `topic-merchant-apply`, CheinRoute.swift:179) | n/a | yes, ticketing-a/zzz-r2-1219f.js:884 | S |
| 8 | order-list | Tap the row address → map | MPC scene-member-order-history/index.wxml:51; index.js:330 | Missing: the row shows title + time only (OrderListView.swift:192-201). Order-detail does have the meeting point → map (OrderDetailView.swift:336-337) | 我的 › 订单 | none (local map) | n/a | no (ticketing-b/zzz-r2-1219f.js:89-95 row = title, when, price) | S |
| 9 | participation-detail | 核验扫码 for a host record (`info.status==1`): scan, then redeem the group / dynamic / QR / coupon code | MP components/scene-member-participation-detail/index.wxml:122; index.js:273-300 | Missing live: `host` is never set live (ParticipationDetailScreen.swift:77). The sample button only toasts (:437-443) | 我的记录 › host record | POST /api/verify/groupcode/redeem ApiVerifyController.java:92; /api/registration/scan_dynamic_code ApiRegistrationController.java:663; /scan_qr_code :680; /api/coupon/verification ApiCouponController.java:514 | admitted (wiredPatterns Cap:2766, 2622, 2623, 2289) | yes, ticketing-a/zzz-r2-1219f.js:885 | L |
| 10 | participation-detail | 商家模板 card → template detail (scope=my) | MP components/scene-member-participation-detail/index.wxml:95; index.js:266-268 | Missing: the hero opens only the topic or activity (ParticipationDetailScreen.swift:100-103) | 我的记录 › record | none (navigation; `template` page exists, CheinRoute.swift:174) | n/a | not proven (not found in ticketing-a r2) | S |
| 11 | participation-detail | 自由探索权益 → free-explore bundle | MP components/scene-member-participation-detail/index.wxml:64; index.js:201-218 (the MP shows it only when `features.freeExploreBundle === true`, :203) | Missing live: samples only (ParticipationDetailScreen.swift:312-315). App/FreeExploreBundleLaunchView.swift exists, but no live link from here | 我的记录 › record | /api/free-explore/bundle/ (Cap:1370 `.liveInProduction`). Controller line not proven | not proven | yes, ticketing-a/zzz-r2-1219f.js:865 | S |

#### Has it

| Page | Function | app file:line |
|---|---|---|
| order-list | status tabs | L13Orders/OrderListView.swift:96-99, 245-253 |
| order-list | load all pages (MP onReachBottom order.js:36) | App/CheinDataL13OrdersLive.swift:57 |
| order-list | retry / sign-in / empty → explore | OrderListView.swift:137-155 |
| order-list | cancel unpaid order | OrderListView.swift:224, 236-262 |
| order-list | 取消并退款 / 申请退款 | OrderListView.swift:216-222 (→ refund) |
| order-list | open detail; copy order no | OrderListView.swift:192, 212, 228 |
| order-list | invoices entry | OrderListView.swift:88-101 |
| order-detail | load retry / sign-in | OrderDetailView.swift:101-116 |
| order-detail | 集合点 → map | OrderDetailView.swift:336-337 |
| order-detail | 复制订单号 | OrderDetailView.swift:326; Screen.swift:463 |
| order-detail | 联系客服 | Screen.swift:456; OrderDetailView.swift:974, 1007 |
| order-detail | 管理席位 | OrderDetailView.swift:390-393 |
| order-detail | 申请开票 (去申请) | OrderDetailView.swift:786-788 |
| order-detail | cancel unpaid / 取消报名 / 申请退款 | OrderDetailView.swift:960-995 |
| order-detail | 查看记录 | OrderDetailView.swift:1002-1004, 1030-1033 |
| order-detail | 加入俱乐部 (opens the club page, not a direct join) | OrderDetailView.swift:932-933 |
| order-detail | 下一期 → topic | OrderDetailView.swift:942-945 |
| refund | refund request (MP does it with a dialog in detail, index.js:617) | L13Orders/RefundView.swift |
| ticket-wallet | 入场码 (dyncode issue) + 重新生成 | TicketViews.swift:848, 1169, 1212 |
| ticket-wallet | 开始游戏 / 查看记录 | TicketViews.swift:1047, 1192 |
| ticket-wallet | open on a ticket (focusId) | TicketViews.swift:402 |
| ticket-wallet | view order | TicketViews.swift:1178 |
| ticket-wallet | seat-invitation claim | Screen.swift:798, 852 |
| ticket-wallet | empty → explore | TicketViews.swift:752 |
| coupon-wallet | tabs, open coupon, shop → map, pull to refresh | L13Orders/CouponViews.swift:64, 138, 157, 74 |
| coupon-detail | QR, countdown, auto refresh, manual refresh, status poll, map | CouponViews.swift:283, 699-806, 874, 640 |
| published-coupons | list, detail, 停发 | L13Orders/L13PublishedCoupons.swift:228, 300-335 |
| invoice-list | tabs, row → detail, 撤回, 申请开票 | L14Wallet/L14Invoices.swift:66, 104, 116-117, 44 |
| invoice-list | 管理抬头 | L14Wallet/L14Sheets.swift:289 |
| invoice-list | 查询结果 / 再查一次 (unknown result) | L14Invoices.swift:54, 58 |
| invoice-apply | pick title, 全选本单位, pick order, submit, add title | L14Invoices.swift:199, 292, 251, 165, 208 |
| invoice-detail | 撤回, 重新申请, 联系客服, view order | L14Invoices.swift:504, 400, 509, 493 |
| invoice-titles | add, edit, delete | L14Invoices.swift:581, 614, 637 |
| invoice-title-edit | save, delete, tax no | L14Invoices.swift:686, 833, 841 |
| points-history | filter, load more, row detail | L14Wallet/L14Funds.swift:62-67, 116, 96 |
| withdraw-history | load more, row detail, apply entry | L14Funds.swift:226, 202, 158 |
| withdraw-apply | contact support to withdraw (MP utils/withdraw-cs.js:8, no create) | L14Funds.swift:247-289 |
| participation-list | tabs, open detail, 查看报名凭证, refresh | L12Passes/ParticipationListScreen.swift:97, 235, 228, 114 |
| participation-detail | 开始游戏, 取消参与 (via order), 联系客服, 角色卡 | ParticipationDetailScreen.swift:452-456, 406-418, 404, 328-332 |

#### Closed on purpose

- 立即支付 / 去支付 (MPC scene-member-order-history/index.wxml:86; scene-member-order-detail/index.wxml:354): `/api/registration/pay` and `/pay/app` are forced off as "virtual-goods" (Cap:998). Live shows a "pay unavailable" line instead, which is open in #1561.
- 提现 create: the MP itself sends no create, only the support popup (utils/withdraw-cs.js:3). `/api/withdrawal/create` is forced off as "bank-withdrawal" (Cap:993).
- MP order-history CTA 去发现城市路线 → app `topic-list` (OrderListView.swift:152). Same function with a different target, not a gap.

#### Already in open PRs

- #1561 (ui/u3-allin13-orders-1226): order-detail "pay unavailable" line for a live unpaid order (OrderDetailView.swift:520-522 in that branch). None of the gaps above.
- #1560 (ui/u3-allin13-wallet-1226): participation-detail 出示核销码 only with a voucher, and the hero is not a button without a source. None of the gaps above.

### Themes

Pages: info-guide info-detail template-detail topic-preview topic-template-detail template-shelf topic-detail topic-tickets my-templates.
Mini-program (MP) root `chengyinhub-xcx/`, app root `/home/user/chein-app/`. CRC = `Core/ChinaReviewedRouteCapability.swift`; "admitted" means the path is in `wiredPatterns` (CRC:2086, checked at CRC:73) unless said otherwise. HTML = `proto/studio-1221:proto/pages/topic-template/zzz-r2-1219f-a.js` (zzz-a) unless named.

Page map: info-guide = `subpackageA/pages/infomation`; info-detail = `subpackageA/pages/infomationdetail`; template-detail = `pages/templatedetail/templatedetail`; topic-preview = `pages/templatedetail/topic-preview`; topic-template-detail = `pages/templatedetail/topic-detail`; template-shelf = `pages/template/index` + component `pages/templatedetail/shelf`; topic-detail = `pages/topic/index/index`; my-templates = the 模板 tab of `subpackageA/pages/myproject` (the app says so at `CheinUI/Sources/L17Topics/U3MyProjectsTemplates.swift:9`); topic-tickets: the MP page `pages/topic/tickets` was deleted 2026-12-17 (`scripts/shot-matrix.js:693`), so there is nothing to compare.

#### Missing (ranked)

| Rank | Page | Function | Mini-program | App | Way in | Server route | Release | HTML | Size |
|---|---|---|---|---|---|---|---|---|---|
| 1 | topic-detail | 开局前准备: the checklist comes from the server and a safety pre-check runs before 开始游玩 (if refused: "现在不能开始") | `pages/topic/index/index.wxml:182,470`; `index.js:758` (play/setup), `:781` openPrep, `:793-818` startPrepPlay → `/api/orient/safety/check` | missing live: the sheet has 3 fixed items (`L17Topics/Topics.swift:3233-3240`), and 开始游玩 waits 700 ms without a request and then opens play (`Topics.swift:3318-3336`); the refused state comes only from a sample state (`:3328`) | Home → theme card → topic-detail (ticket held) → 开局前准备 row (`Topics.swift:1364`) | GET /api/play/setup (`ApiTopicPlaySetupController.java:80`); POST /api/orient/safety/check (`ApiOrientController.java:155`, class `/api/orient` :31) | admitted (CRC:2584, CRC:2503) | yes (zzz-a topic-detail prepRow; app cites it at `Topics.swift:1386`) | M |
| 2 | topic-detail | 参与品牌 / 合作伙伴: merchants and clubs on the route; tap opens the club page or the merchant | `index.wxml:256-268`; `index.js:1368` buildLineup, `:1410` onLineupTap | missing live: the section is drawn only `if !liveMode` (`Topics.swift:1490`, rows `:1499-1509`) | Home → theme card → topic-detail | data in POST /api/topic/info-to-user (`ApiTopicController.java:2365`), already read | admitted (CRC:2699) | yes (zzz-a:338) | M |
| 3 | topic-template-detail | 分享主题模板 (dock share button) | `pages/templatedetail/topic-detail/index.wxml:44`; `index.js:294` onShareAppMessage | missing in Release: ⋯ and the dock share show only `if CheinData.samplesAllowed` (`Templates.swift:1204-1206`, `:1250-1255`); Core already builds the link `Core/PublicContentShareLink.swift:38` `topicTemplate(id:)` | 发布 tab → template-shelf → theme → topic-preview → 详情 | none (share link only) | n/a (no request) | yes (zzz-a:658 `glassBtn('share'…)`) | S |
| 4 | template-detail | 节点预览: shows the stop's question or options and the answer field; 完成预览 | `templatedetail.wxml:240` (capability chip), `:278-306` sheet; `templatedetail.js:452,474-503` | missing live: "Live: no 节点预览" (`Templates.swift:601-602`); sheet exists for previews only (`Templates.swift:809-875`) | 发布 tab → template-shelf → 玩法 → game → 能力 | data in POST /api/template/info (`ApiTemplateController.java:669`) | admitted (CRC:2674) | yes (zzz-a:617 list `sheet: 'preview'`) | M |
| 5 | template-detail (my own) | 审核反馈: the server's rejection reason on a rejected template | `templatedetail.wxml:79` (`info.reason`) | missing live: shows "未通过" without the reason (`Templates.swift:403-405`) | 发布 tab → shelf → 我的模板 → row → 查看 | POST /api/template/myinfo (`ApiTemplateController.java:803`) | admitted (CRC:2677) | yes (zzz-a:606 "未通过 · 封面含第三方商标") | S |
| 6 | my-templates | Row actions 下架 / 删除 on a live own template | `subpackageA/pages/myproject/index.wxml:102` tplToggle, `:104` tplDelete; `index.js:1055` updateLibraryStatus, `:1074,1174` delete | missing in the live list menu: 下架 only `!row.live`, 删除 only `!row.live` (`MyTemplates.swift:552-557`). Can be reached by 查看 → 管理 (`Templates.swift:641-650`, live write `App/CheinDataL17TopicsLive.swift:389-392`) | 发布 tab → shelf → person icon (`TemplatesFidShelf.swift:94`) → ⋯ on a row | POST /api/template/updateLibraryStatus (`ApiTemplateController.java:356`); POST /api/template/delete (`:322`) | admitted (CRC:2688, CRC:2671) | yes (`proto/pages/topic-template/my-templates.js:65-66`) | S |
| 7 | topic-detail (owner) | 转为正式主题 (Beta) and 移交给俱乐部承接 (pick a club, confirm) | `index.wxml:113-115,124-126`; `index.js:1699` graduate, `:1731` transfer, `:1761` club pick | missing on the L17 page (no code in `CheinUI/Sources/L17Topics`). The old `App/TopicDetailView.swift:678-698` has them, but topic-detail renders `L17TopicDetail` (`Catalog.swift:261`) | Home → own theme → topic-detail | POST /api/topic/beta/graduate (`ApiTopicController.java:1881`); POST /api/topic/transfer-to-club (`:1635`); POST /api/club/my (`ApiClubController.java:1531`) | admitted (popupCloseOwnerGrant CRC:298-301, wiredPatterns CRC:2689, 2709, 2186) | no (not in zzz-a/topic.js) | M |
| 8 | topic-template-detail | 节点 picture rail: tap opens a large picture; image credits (封面 · …) | `topic-detail/index.wxml:86-94`; `index.js:215-250` attribution, `:282` previewNode | missing: the page has the stops list only (`Templates.swift:1304-1322`); no credit read in L17 (grep: none) | as rank 3 | GET /api/media/asset/attribution (`ApiMediaAssetController.java:31`, class `/api/media/asset` :8) | admitted (CRC:584, CRC:2687) | no (zzz-a:654 draws stops, no rail) | M |
| 9 | template-detail | Picture rail with several pictures; tap opens a large picture | `templatedetail.wxml:174-180`; `templatedetail.js:457` | missing: only the cover opens the viewer (`Templates.swift:265-266`) | as rank 4 | data in POST /api/template/info | admitted (CRC:2674) | no (zzz-a:573-621 hero viewer only) | S |
| 10 | topic-detail | Tap a review photo to see it large | `index.wxml:341`; `index.js:1594` previewCommentImg | missing: photos are drawn but cannot be tapped (`TopicReviews.swift:538-549`) | Home → theme card → topic-detail → 评价 | none | n/a | not proven | S |
| 11 | template-shelf | Bell → messages | `pages/template/index.wxml:14`; `index.js:204` goInbox | missing on the page: the bar has search and 我的模板 only (`TemplatesFidShelf.swift:93-94`); messages can be reached from other pages | 发布 tab | none (page link) | n/a | no (zzz-a:700 nav right = search, my-templates) | S |

#### Has it

| Page | Function | app file:line |
|---|---|---|
| info-guide | 3 mode rows (城市定向 / 自由探索 / 漫游) | `L17Topics/Info.swift:97-99` |
| info-guide | 现成玩法 rows → template-detail; 更多玩法 | `Info.swift:159-163,168`; `:186-189` |
| info-guide | template error retry / empty 去发布广场 | `Info.swift:143-153` |
| info-guide | 玩法文档 rows → detail; error retry; empty | `Info.swift:194-215` |
| info-detail | article; missing link / empty / error retry | `Info.swift:297-325` |
| info-detail | share | `Info.swift:365-369` |
| template-detail | 应用 → editor (public) / 继续编辑 (own) | `Templates.swift:334-346` |
| template-detail | share (dock and ⋯) | `Templates.swift:290-293,749-750` |
| template-detail | 详情 / 能力 tabs | `Templates.swift:279` |
| template-detail | cover viewer; 适用场景 tag → shelf | `Templates.swift:265`; `:483-485` |
| template-detail | own: edit, copy, 下架/重新上架, delete | `Templates.swift:641-650,125-170` |
| template-detail | error / missing-param → 去模板货架 | `Templates.swift:215-222` |
| topic-preview | card deck tap; 详情 → topic-template-detail | `TemplatesFidPreview.swift:220-250,185-187` |
| topic-preview | error retry, missing-param | `TemplatesFidPreview.swift:72-90` |
| topic-template-detail | tabs; chapter flip; stop → template-detail | `Templates.swift:1240,1304-1318` |
| topic-template-detail | error retry, missing-param | `Templates.swift:1124-1140` |
| template-shelf | 主题 / 玩法 tabs, search, tag filters, 全部分类 sheet | `TemplatesFidShelf.swift:93-96,639,680-690` |
| template-shelf | open theme / game; retry; empty → publish | `TemplatesFidShelf.swift:692-699,103-126` |
| topic-detail | 收藏 | `TopicPlayerActions.swift:225`; live `App/CheinDataL17TopicsLive.swift:1040` |
| topic-detail | share, poster, text size, run history | `Topics.swift:522-545` |
| topic-detail | report topic (menu and text link) | `Topics.swift:547,1529-1533` |
| topic-detail | sessions → ticket → sign-up | `Topics.swift:836,908`; `TopicPlayerActions.swift:301-303` |
| topic-detail | free self-play | `Topics.swift:823-839` |
| topic-detail | 去票夹 (ticket wallet on this route) | `Topics.swift:882-885` |
| topic-detail | 组队 section → team pages | `Topics.swift:1488`; `TopicPlayerActions.swift:588,678` |
| topic-detail | reviews: write (stars, text, photos), report, spoiler reveal, 全部评价 | `Topics.swift:1522-1528`; `TopicReviews.swift:327,454,493,570-700` |
| topic-detail | chapters open; locked chapter line | `Topics.swift:1835-1845` |
| topic-detail | route map; stop place → Maps | `Topics.swift:2030,2090`; `TopicStopMap.swift:86-105` |
| my-templates | tabs; row → detail; 编辑 / 查看; favourites, imports; empty actions | `MyTemplates.swift:526-571,407-430` |

#### Closed on purpose

- topic-detail paid self-play: 立即解锁 paywall, buy sheet with 自玩通行证 and 双人/小队票 (MP `index.wxml:402,533-539`, `index.js:594-621,1966`). This is on the closed list (passes for sale). App: "v1 sells nothing in the app" (`Topics.swift:1837`); only free self-play is offered (`L17TopicsData.swift:872`, `:1106-1108`).
- Newcomer coupon filled in at the paid self-play checkout (MP `index.js:925-944`, POST /api/coupon/newcomer and /newcomer/claim, `ApiCouponController.java:303,311`). It belongs to the paid checkout above. The route is also not marked in CRC; it is only in `server-routes-master.json:933-934`.
- 主要角色 NPC cards (MP `index.js:636-646`, /api/ai/npc/profile). On the closed list: AI.
- my-projects 模板 pane (提交广场, 撤回, 审核记录 / 申诉): hidden behind `U3MyProjectsTemplatesGate.enabled = false` (`U3MyProjectsTemplatesModel.swift:13`) and debug-only switches (`:18-27`).
- Not compared (merchant side, not a player function): template tab's merchant notes, retries and 发布 FAB (`pages/template/index.wxml:20-45`).

#### Assigned to the themes row of group 13 (listed, not ranked)

- 用这个模板 on topic-preview and topic-template-detail: POST /api/template/topic-template/use (`ApiTopicTemplateController.java:180`; MP `pages/templatedetail/utils/topic-use-flow.js:44`, `topic-detail/index.js:289`, `topic-preview/index.js:226`). App: hidden live unless the writer is installed (`TemplatesFidKit.swift:890-894`). The writer is gated by default (`App/TopicTemplateUseSection.swift:9-12`) and installed only with playerWritesEnabled (`:35-36`). CRC:1955/2683 admitted.
- 举报 template: POST /api/template/report (`ApiTemplateController.java:741`) and /api/template/personal-report (`:761`); MP `templatedetail.wxml:269-270`, `templatedetail.js:304-357`. App hides it live (`Templates.swift:655-656,672-678`); the topic-template-detail ⋯ with 举报 shows only in previews (`Templates.swift:1204-1214`). HTML: `template.js:478,672`.

#### Already in open PRs

- None. The theme PRs in openprs.txt (#1474, #1424, #1361, #1313, #1322) show no L17 or `App/CheinDataL17TopicsLive.swift` diff against `origin/ui/u3-base35-1226`, so they are already in the base. No group-13 themes PR is listed yet.
