# Sitemap proposal 12-19 — initiative C (structure cut)

**For owner review. No code changes.** Spec: `handoff/INITIATIVES-1219.md` § C. Classes S / H / C from
`handoff/NATIVE-RULES.md` § 0. Navigation rules R1–R3 from the same file.

Sources read (read-only):
- iOS app: `origin/qa/parity-1219` @ `2b56db1c3` — every `CheinPageSpec` in `CheinUI/Sources/L01…L20/Catalog.swift`,
  the cross-lane router (`CheinUI/Sources/CheinRoute/CheinRoute.swift`, `CheinSessionPage.path(for:)`), the app root
  (`App/QuestifyApp.swift` → `CheinAppRoot`), the mini-program page host (`App/MPReviewedPageScreen.swift`), the release
  gate (`Core/PlayerLaunch.swift`) and the tab definitions (`Core/RootTab.swift`, `CheinUI/Sources/L01Frame/L01Dock.swift`).
- Mini-program: `XXsocietyee/chengyin` @ `8026a0c9`, `chengyinhub-xcx/app.json` (pages + subPackages + tabBar) and each
  page's `.json` `navigationBarTitleText`.
- Owner cuts: `proto/pages/zzz-integrate-1218/whats-new.js` and `proto/pages/core/01-review-1218.js` on
  `origin/proto/integrated-1218` (12-19 rounds 1 and 2).

## 1. Page count — today vs proposed

| | Pages |
|---|---:|
| Mini-program (`app.json`: 5 main + 165 in 32 subpackages) | **170** |
| iOS today — native page ids (`CheinPageSpec`, 20 lanes) | **218** |
| iOS today — `App/` mini-program host routes with no native page id: player-facing | 8 |
| iOS today — `App/` host routes for merchant center / coop (hidden in Release by `PlayerLaunch`) | 36 |
| **iOS today — total routable pages** | **262** (226 reachable in a Release player build) |
| **Proposed player app** | **98** (76 player + 12 club admin + 10 creator / organizer) |

Proposed = 97 native ids kept + 1 `App/` route kept (商家主页). The cut is −164 against 262 (−63 %), −128 against the
226 reachable in Release. Of the 218 native ids: **97 keep · 109 merge · 12 drop**. Of the 8 player `App/` routes:
1 keep · 6 merge · 1 drop. The 36 merchant / coop routes leave the player sitemap (Q9).

Class split of the 218 native ids today: **S 141 · H 61 · C 16**. Of the 98 proposed: **S 63 · H 25 · C 10**.

Why the count is high today:
1. **Two implementations of one page.** 30 native ids share a mini-program source with another id (e.g. `home` /
   `home-feed`, `post-feed` / `square`, `badges` / `p3-badge-wall` / `collection-book`, `impact-month` /
   `tools-monthly-recap`, `play-hub` / `roam-start`, three 自由探索 pages, four template-detail pages).
2. **Lane borders became page borders.** Each prototype lane registered its own list, detail, code and result page
   (four 出示码 pages, four run-result pages, two invite landings, two profile pages).
3. **A second club model.** `L07Discord` (14 pages: servers, categories, roles, server profile) has no mini-program
   source and duplicates clubs + chat.
4. **States registered as pages** (search-results, checkout-success, roam-map, invoice-title-edit, crop …).

## 2. Navigation today (three conflicting tab definitions)

| Where | Tabs | Problem |
|---|---|---|
| Mini-program `app.json` tabBar | 首页 · 漫游 · 发布 · 俱乐部 · 我的 | 发布 is an action (R2: "Use a tab bar to support navigation, not to provide actions"). |
| `Core/RootTab.swift` | home · roam · publish · club · mine | Same as MP; used by the `App/` host (`rootTabSwitch`). |
| Shipped shell `L01Dock` (`CheinUI/Sources/L01Frame/Shell.swift`) | 首页 · 漫游 · 俱乐部 · 帖文 + avatar → 主页 / 频道 menu | Hand-built `HStack` dock, not `TabView` (breaks R2); 我的 and 频道 are behind an avatar menu; no search tab. |

## 3. Proposed navigation

Four tabs + search, system `TabView` (R2): **首页 · 漫游 · 俱乐部 · 我的 · 🔍 搜索 (`Tab(role: .search)`)**.
Active run = `.tabViewBottomAccessory` mini bar. 消息 = toolbar button with badge on 首页 and 俱乐部 (Q1).
发布 leaves the tab bar: a **+** toolbar item on 俱乐部 (帖文 / 活动) and 我的 › 创作 (Q2).
Club admin and creator pages are pushed from their owner's page, never a tab.

```mermaid
flowchart TB
  subgraph TABS["System TabView (R2)"]
    T1["首页 home"]
    T2["漫游 roam"]
    T3["俱乐部 clubs"]
    T4["我的 me"]
    T5["🔍 search · role .search"]
  end
  ACC["Active run mini bar · tabViewBottomAccessory"] -.-> PLAY

  T1 --> TL["全部 topic-list · 主题 / 活动"]
  T1 --> TD["topic-detail"]
  T1 --> AD["activity-detail"]
  T1 --> PC["play-circle 自由探索"]
  T1 --> MK["market 通行证"] --> MP["market-pass"]
  T1 -. toolbar .-> IM["消息 im-list · 通知 pinned"] --> CH["im-chat"] --> CI["channel-info"]
  T1 -. toolbar .-> SC["scan-entry"]
  TL --> TD
  TL --> AD
  TD --> AD
  AD --> CO["checkout sheet"] --> TK
  AD --> TJ["team-join / team-create"]

  T2 --> RS["roam-start sheet"] --> PLAY
  T2 --> POI["poi-detail"] --> PCH["poi-challenge"]
  T2 --> OR["official-routes"] --> ORD["official-route"]
  T2 --> MT["my-teams"] --> TM["team-detail · lobby / status / leader"]
  subgraph PLAY["Play (C · full-screen cover, system close leading)"]
    RSN["roam-session"]
    ORI["orienteering HUD"]
    GM["monopoly · city-fog · journey-xmas"]
    PM["play-merchant"]
  end
  PLAY --> JR["journey-report 本局结果"]

  T3 --> CD["club-detail"] --> CM["club-members"]
  T3 --> PF["帖文 segment"] --> PD["post-detail"]
  T3 -. plus .-> PCO["post-compose / publish-activity"]
  T3 -. toolbar .-> IM
  CD --> CH
  CD -->|admin| CW["club-workbench + 11 admin pages"]
  CD --> AD

  T4 --> PP["roam-passport header"] --> BG["badges 收集册"] --> B3["badge-3d"]
  T4 --> RC["tools-monthly-recap"]
  T4 --> RH["roam-history"] --> JR
  T4 --> TK["ticket-wallet 票夹"] --> TC["ticket-detail · 出示码 sheet"]
  T4 --> OL["order-list"] --> OD["order-detail"] --> IV["invoice-list"]
  T4 --> GR["growth"] --> LB["leaderboard"]
  T4 --> UP["user-profile"] --> FL["follow-list"]
  T4 --> CR["创作 my-projects + organizer + earnings (10)"]
  T4 --> ST["settings"] --> PRV["privacy"]
  ST --> AB["about"]
  ST --> DR["deregister"]

  T5 --> SR["results: topics · activities · clubs · people"]
```

Tab contents (proposed):
- **首页** — hero, 推荐主题, 官方活动, 通行证 card, 自由探索; toolbar: 扫一扫, 消息, city picker.
- **漫游** — map (fog, 附近的局 layer, activities layer from 地图找活动), 开始漫游, 官方线路, 我的队伍.
- **俱乐部** — segments 发现 / 我加入的 / 帖文; toolbar: 消息, +.
- **我的** — passport header (character card, goals, 今日城市签), 收集册, 回顾, 漫游记录, 票夹, 订单, 成长, 邀请,
  收藏, 创作, 设置. Profile and 关注 from the header.
- **搜索** — one `.searchable` page; scopes 主题 / 活动 / 俱乐部 / 人.

## 4. Full table

Columns: page title (as registered), route (lane · page id, or `App` · MP host), mini-program source (`app-only` =
no MP page), class (S / H / C), proposal, reason. Merge targets are always a kept page.

### 4.1 Native pages (218)

| Page | Route | Source | Class | Proposal | Reason |
|---|---|---|---|---|---|
| 首页 | `L01Frame` · `home` | `pages/index/index` | H | **Keep** | Tab 1 root (首页). Discovery hero + topics + activities. |
| 漫游 | `L01Frame` · `roam` | `pages/roam/index` | H | **Keep** | Tab 2 root (漫游). MapKit + fog overlay. |
| 俱乐部 | `L01Frame` · `clubs` | `pages/talent/list/index` | S | **Keep** | Tab 3 root (俱乐部). Gains a 帖文 segment and 我加入的 segment. |
| 帖文 | `L01Frame` · `post-feed` | `pages/square/list/index` | S | Merge → `clubs` | 帖文 is community content; becomes a segment of 俱乐部, not its own tab (frees a tab slot). |
| 模板 | `L01Frame` · `template` | `pages/template/index (MP tab 发布)` | S | Merge → `my-projects` | MP 发布 tab is a creator action; R2 forbids action tabs. Reached from 我的 › 创作 and a + toolbar item. |
| 主页 | `L01Frame` · `me` | `pages/member/index/index` | S | **Keep** | Tab 4 root (我的). Passport summary on top, account rows below. |
| 频道 | `L01Frame` · `channel` | `app-only` | S | Merge → `im-list` | Avatar-menu 频道 duplicates the message list (Telegram model: one inbox). |
| 登录 | `L01Frame` · `login` | `app-only (MP wx.login)` | S | **Keep** | Sign in with Apple sheet; deferred sign-in. |
| 欢迎 | `L01Frame` · `onb-hero` | `app-only` | H | **Keep** | Becomes the single onboarding flow (steps: hero → location → first stamp → account). |
| 开启定位 | `L01Frame` · `onb-location` | `app-only` | S | Merge → `onb-hero` | Step of onboarding; system permission prompt. |
| 第一枚印 | `L01Frame` · `onb-stamp` | `subpackageP3/pages/stamp-camera/index/index` | H | Merge → `onb-hero` | Step of onboarding (reuses stamp camera). |
| 延迟登录 | `L01Frame` · `onb-account` | `app-only` | S | Merge → `login` | Deferred sign-in is the login sheet. |
| 本月足迹 | `L01Frame` · `impact-month` | `subpackageTools/monthly-recap/index` | H | Merge → `tools-monthly-recap` | Same MP source as tools-monthly-recap; two native pages for one page. |
| 老城记忆 | `L01Frame` · `impact-memory` | `subpackageRoam/history/index` | H | Merge → `roam-history` | Same MP source as roam-history; not built natively (owner decision). |
| 夜行安全 | `L01Frame` · `safety-share` | `app-only` | S | Merge → `orienteering` | Night safety share is a row in the play 更多 sheet (system share sheet), not a page. |
| 附近可见 | `L01Frame` · `privacy-nearby` | `app-only` | S | Merge → `privacy` | Nearby visibility is a toggle in 隐私. |
| 小组件 | `L01Frame` · `widgets-gallery` | `app-only` | H | ~~Drop~~ | Widgets live in the system widget gallery (initiative D); an in-app gallery page is a demo. |
| 首页 | `L02Discover` · `home-feed` | `pages/index/index` | H | Merge → `home` | Duplicate of home (same MP source). |
| 推荐主题 | `L02Discover` · `topic-list` | `pages/index/index (topics) · pages/topic/catalog/index` | H | **Keep** | The one 全部 list from 首页, with scope 主题 / 活动. |
| 官方活动 | `L02Discover` · `activity-list` | `pages/activity/list/index` | S | Merge → `topic-list` | Scope of the 全部 list instead of a second list page. |
| 官方活动邀约 | `L02Discover` · `official-inbox` | `pages/activity/official-inbox/index` | S | Merge → `official-organizer` | Organizer pages: one 主办 hub with segments. |
| 我发布的 | `L02Discover` · `official-mine` | `pages/activity/official-mine/index` | S | Merge → `official-organizer` | Organizer pages: one 主办 hub with segments. |
| 主办控制台 | `L02Discover` · `official-organizer` | `pages/activity/official-organizer/index` | S | **Keep** | Organizer hub (我的 › 创作). Not on a tab. |
| 成为商家 | `L02Discover` · `merchant-intro` | `pages/merchant/apply/index` | S | ~~Drop~~ | Merchant onboarding is hidden in Release (PlayerLaunch); remove from the player sitemap. |
| 搜索 | `L02Discover` · `search` | `pages/search2/index` | S | **Keep** | Tab(role: .search). |
| 搜索结果 | `L02Discover` · `search-results` | `pages/search2/result/index` | S | Merge → `search` | Results are the search tab's own state (.searchable), not a push. |
| 地图找活动 | `L02Discover` · `search-map` | `pages/searchmap/index` | H | Merge → `roam` | Activities on a map = a layer of the 漫游 map. |
| 选择城市 | `L02Discover` · `city-picker` | `app-only (MP component)` | S | **Keep** | Sheet. |
| 帖文 | `L02Discover` · `square` | `pages/square/list/index` | S | Merge → `clubs` | Duplicate of post-feed (same MP source). |
| 我的收藏 | `L02Discover` · `my-likes` | `pages/mylike/mylike` | S | **Keep** | 我的 › 收藏. |
| 通知 | `L02Discover` · `notifications` | `app-only` | S | Merge → `im-list` | Pinned 通知 row at the top of 消息 (Telegram model) instead of a second inbox. |
| 通知设置 | `L02Discover` · `notify-settings` | `app-only` | S | Merge → `settings` | Section of 设置. |
| 扫一扫 | `L02Discover` · `scan-entry` | `app-only (MP wx.scanCode)` | S | **Keep** | One scanner; toolbar action on 首页 and in play. |
| 开始漫游 | `L03RoamLive` · `roam-start` | `pages/play/index` | H | **Keep** | Sheet from 漫游 (开始漫游). |
| 漫游中 | `L03RoamLive` · `roam-session` | `subpackageRoam/session/index` | C | **Keep** | Live roam HUD (map + fog). Keep separate from the orienteering HUD for now (Q3). |
| 城市地图 | `L03RoamLive` · `roam-map` | `pages/roam/index` | H | Merge → `roam` | Same MP source as roam. |
| 附近的局 | `L03RoamLive` · `roam-nearby` | `subpackageRoam/nearby/index` | H | Merge → `roam` | 附近的局 = map layer + list sheet on 漫游. |
| 据点详情 | `L03RoamLive` · `poi-detail` | `subpackageRoam/poi-detail/index` | H | **Keep** | Station card (据点); 常客 row already removed in proto. |
| 官方线路 | `L03RoamLive` · `official-routes` | `subpackageRoam/official-routes/index` | S | **Keep** | 漫游 › 官方线路. |
| 线路详情 | `L03RoamLive` · `official-route` | `subpackageRoam/official-route/index` | H | **Keep** | Route detail. |
| 漫游护照 | `L04Passport` · `roam-passport` | `app-only (native superset)` | H | **Keep** | Header of 我的 tab; passport sets and stamps. |
| 漫游记录 | `L04Passport` · `roam-history` | `subpackageRoam/history/index` | S | **Keep** | 我的 › 漫游记录. |
| 本次漫游 | `L04Passport` · `roam-record` | `subpackageRoam/session/index (ended state)` | H | Merge → `journey-report` | One run-result page for solo and team runs. |
| 今日城市签 | `L04Passport` · `city-stamp` | `subpackageRoam/citystamp/index` | H | Merge → `roam-passport` | 今日城市签 is a passport card + sheet. |
| 核销码 | `L04Passport` · `citynode-code` | `subpackageRoam/citynode-code/index` | S | Merge → `ticket-detail` | One 出示码 sheet for every code (ticket, coupon, node, club group). |
| 月度回顾 | `L04Passport` · `tools-monthly-recap` | `subpackageTools/monthly-recap/index` | H | **Keep** | 我的 › 回顾 (the only recap page left). |
| 探索目标 | `L04Passport` · `tools-goals` | `subpackageTools/exploration-goals/index` | S | Merge → `roam-passport` | Goals section of the passport. |
| 那年今日 | `L04Passport` · `tools-anniversary` | `subpackageTools/anniversary/index` | H | Merge → `tools-monthly-recap` | 那年今日 is a card in the recap (and a notification), not a page. |
| 导出探索记录 | `L04Passport` · `tools-export` | `subpackageTools/exploration-export/index` | S | Merge → `privacy` | Data export lives with privacy (设置 › 隐私). |
| 本局战报 | `L05Journey` · `journey-report` | `subpackageJourney/pages/report/index` | H | **Keep** | Canonical run result (本局结果): stats, route, story recap, share 3:4. |
| 同行邀请 | `L05Journey` · `journey-landing` | `subpackageJourney/pages/landing/index` | H | Merge → `team-join` | Two invite landings (同行邀请 / 加入队伍) → one. |
| 开局大厅 | `L05Journey` · `journey-seats` | `subpackageJourney/pages/seats/index` | H | Merge → `team-detail` | 开局大厅 = team-detail in its waiting state. |
| 邀请与收益 | `L05Journey` · `journey-promo` | `subpackageJourney/pages/promo/index` | S | Merge → `invite` | 邀请与收益 and 邀请记录 are the same list. |
| 结算 | `L05Journey` · `journey-settle` | `subpackageJourney/pages/settle/index` | S | Merge → `checkout` | One checkout. |
| 圣诞寻树 | `L05Journey` · `journey-xmas` | `subpackageJourney/pages/xmas/index` | C | **Keep** | Seasonal game (one page; city picker inside). |
| 圣诞寻树 | `L05Journey` · `journey-xmas-city` | `subpackageJourney/pages/xmas/city/index` | C | Merge → `journey-xmas` | Step of the same game. |
| 勋章 | `L05Journey` · `p3-badge-wall` | `subpackageP3/pages/badge-wall/index/index` | H | Merge → `badges` | Duplicate of badges (same MP source). |
| 徽章 | `L05Journey` · `p3-badge-3d` | `subpackageP3/pages/badge-3d/index` | C | Merge → `badge-3d` | Duplicate of badge-3d. |
| 邮票 | `L05Journey` · `p3-stamp-album` | `subpackageP3/pages/stamp-album/index/index` | H | Merge → `badges` | Segment of 收集册. |
| 集邮相机 | `L05Journey` · `p3-stamp-camera` | `subpackageP3/pages/stamp-camera/index/index` | C | **Keep** | Stamp camera (full-screen cover). |
| 藏品 | `L05Journey` · `p3-object-cards` | `subpackageP3/pages/object-cards/index/index` | H | Merge → `badges` | Segment of 收集册. |
| 消息 | `L06Messages` · `im-list` | `subpackageB/pages/im/list/index` | S | **Keep** | 消息 inbox (toolbar on 首页 / 俱乐部 — see Q1). |
| 聊天 | `L06Messages` · `im-chat` | `subpackageB/pages/im/chat/index` | S | **Keep** | One chat view for 1:1, group and club channel. |
| 新消息 | `L06Messages` · `im-new` | `app-only` | S | **Keep** | Compose sheet: new message or new group. |
| 主页 | `L06Messages` · `friend-profile` | `pages/userinfo/userinfo` | S | Merge → `user-profile` | Two profile pages for one person. |
| 黑名单 | `L06Messages` · `blocked-users` | `app-only` | S | Merge → `privacy` | List inside 隐私. |
| 私信与帖文隐私 | `L06Messages` · `social-privacy` | `app-only` | S | Merge → `privacy` | Section of 隐私. |
| 新建群聊 | `L06Messages` · `channel-create` | `app-only` | S | Merge → `im-new` | Mode of the compose sheet. |
| 频道 | `L06Messages` · `channel-chat` | `app-only (POST api/club/chat)` | S | Merge → `im-chat` | Same chat view in group mode. |
| 频道信息 | `L06Messages` · `channel-info` | `app-only` | S | **Keep** | Chat / channel info (mute, members). |
| 帖文 | `L06Messages` · `post-detail` | `pages/square/detail/index` | S | **Keep** | Post. |
| 新建帖文 | `L06Messages` · `post-compose` | `app-only (MP pages/publish/fabu/index)` | S | **Keep** | Compose sheet. |
| 活动 | `L07Discord` · `dc-events` | `app-only` | S | Merge → `club-detail` | Discord server model duplicates clubs; events are a club section. |
| 活动详情 | `L07Discord` · `dc-event` | `app-only` | H | Merge → `activity-detail` | One activity detail. |
| 日历 | `L07Discord` · `dc-calendar` | `app-only` | S | ~~Drop~~ | Calendar view nobody asked for; 添加到日历 uses EventKit from activity-detail. |
| 创建活动 | `L07Discord` · `dc-event-create` | `app-only` | S | Merge → `publish-activity` | One publish flow. |
| 创建频道 | `L07Discord` · `dc-channel-create` | `app-only` | S | Merge → `im-new` | Mode of the compose sheet. |
| 创建分类 | `L07Discord` · `dc-category-create` | `app-only` | S | ~~Drop~~ | Channel categories are a Discord concept with no MP or player need. |
| 频道设置 | `L07Discord` · `dc-channel-settings` | `app-only` | S | Merge → `channel-info` | One info page. |
| 创建服务器 | `L07Discord` · `dc-server-create` | `app-only` | S | Merge → `club-create` | A server is a club. |
| 加入服务器 | `L07Discord` · `dc-join` | `app-only` | S | Merge → `club-detail` | 加入 is the club page's primary button. |
| 搜索 | `L07Discord` · `dc-search` | `app-only` | S | Merge → `search` | One search. |
| 通知 | `L07Discord` · `dc-notify` | `app-only` | S | Merge → `channel-info` | Per-chat mute lives in chat info. |
| 频道和身份组 | `L07Discord` · `dc-roles` | `app-only` | S | Merge → `club-roles` | One roles page. |
| 身份组 | `L07Discord` · `dc-role-edit` | `app-only` | S | Merge → `club-roles` | Edit sheet of club-roles. |
| 服务器个人资料 | `L07Discord` · `dc-server-profile` | `app-only` | S | ~~Drop~~ | Per-server nickname; no MP equivalent, rare. |
| 俱乐部 | `L08Clubs` · `club-detail` | `pages/club/detail/index` | H | **Keep** | Club page (cover, events, channel, members). |
| 成员 | `L08Clubs` · `club-members` | `app-only (club detail section)` | S | **Keep** | Members + join requests + moderation. |
| 俱乐部 | `L08Clubs` · `club-mine` | `app-only` | S | Merge → `clubs` | 我加入的 segment of 俱乐部. |
| 俱乐部勋章 | `L08Clubs` · `club-badges` | `pages/club/badges/index` | H | **Keep** | Club admin: club-issued badges. |
| 成为主理人 | `L08Clubs` · `club-apply` | `pages/club/apply/index` | S | Merge → `club-create` | Apply + create = one flow. |
| 创建俱乐部 | `L08Clubs` · `club-create` | `pages/club/create/index` | S | **Keep** | Create flow (sheet with NavigationStack). |
| 编辑资料 | `L08Clubs` · `club-edit` | `pages/club/edit/index` | S | **Keep** | Club admin. |
| 报名名册 | `L08Clubs` · `club-enroll` | `pages/club/enroll/index` | S | Merge → `club-event-ops` | Roster is a section of event ops. |
| 入会申请 | `L08Clubs` · `club-join-requests` | `pages/club/join-requests/index` | S | Merge → `club-members` | Section of members. |
| 角色与权限 | `L08Clubs` · `club-roles` | `pages/club/roles/index` | S | **Keep** | Club admin. |
| 团核销码 | `L08Clubs` · `club-group-code` | `pages/club/group-code/index` | S | Merge → `ticket-detail` | One 出示码 sheet. |
| 群发通知 | `L08Clubs` · `club-notify` | `pages/club/notify/index` | S | **Keep** | Broadcast compose sheet. |
| 转让主理人 | `L08Clubs` · `club-transfer` | `app-only` | S | Merge → `club-roles` | Action inside roles. |
| AI 策划 | `L08Clubs` · `club-ai-plan` | `app-only` | H | **Keep** | AI 策划 (see Q6). |
| 俱乐部管理 | `L09ClubOffice` · `club-workbench` | `pages/club/workbench/index` | S | **Keep** | Club admin hub (entry from club-detail for admins). |
| 核销详情 | `L09ClubOffice` · `club-checkin` | `pages/club/checkin-detail/index` | S | **Keep** | Club admin. |
| 客户 | `L09ClubOffice` · `club-customers` | `pages/club/customers/index` | S | **Keep** | Club admin. |
| 客户 | `L09ClubOffice` · `club-customer-detail` | `pages/club/customer-detail/index` | S | **Keep** | Club admin. |
| 俱乐部结算 | `L09ClubOffice` · `club-settlement` | `pages/club/settlement/index` | S | **Keep** | Club admin. |
| 个人收款 | `L09ClubOffice` · `club-payout` | `pages/club/payout-receiver/index` | S | Merge → `club-settlement` | Payout account is a section of settlement. |
| 活动运营 | `L09ClubOffice` · `club-event-ops` | `pages/club/event-ops/index` | S | **Keep** | Club admin. |
| 成员治理 | `L09ClubOffice` · `club-governance` | `pages/club/governance/index` | S | Merge → `club-members` | Moderation actions on members. |
| 活动导演台 | `L09ClubOffice` · `club-director` | `app-only (extends pages/club/event-ops)` | H | **Keep** | Live director console. |
| 发起组队 | `L10Teams` · `team-create` | `app-only` | S | **Keep** | Sheet. |
| 队伍详情 | `L10Teams` · `team-detail` | `pages/team/detail/index` | H | **Keep** | Team status (progress + map); also lobby and leader mode. |
| 加入队伍 | `L10Teams` · `team-join` | `pages/team/join/index` | S | **Keep** | The one invite landing. |
| 我的队伍 | `L10Teams` · `my-teams` | `subpackageRoam/my-teams/index` | S | **Keep** | 漫游 › 我的队伍. |
| 活动详情 | `L10Teams` · `club-topic-detail` | `pages/club/topic-detail/index` | H | Merge → `activity-detail` | Both are 活动详情. |
| 剧情与玩法 | `L10Teams` · `club-topic-story` | `pages/club/topic-story/index` | H | Merge → `topic-detail` | Story section of topic detail. |
| 活动详情 | `L11Checkout` · `activity-detail` | `pages/activity/detail/index` | H | **Keep** | The one activity detail (official / club variants). |
| 官方活动 | `L11Checkout` · `official-detail` | `pages/activity/official-detail/index` | H | Merge → `activity-detail` | Variant of the same page. |
| 结算 | `L11Checkout` · `checkout` | `pages/activity/baoming/baoming` | S | **Keep** | Checkout (Apple Pay / IAP). |
| 支付成功 | `L11Checkout` · `checkout-success` | `app-only` | S | Merge → `checkout` | Final state of checkout. |
| 参与人信息 | `L11Checkout` · `participant-pick` | `pages/address/address` | S | Merge → `address-list` | Same MP source. |
| 通行证 | `L12Passes` · `market` | `subpackageMember/market/passes/index` | S | **Keep** | 通行证 store. |
| 通行证详情 | `L12Passes` · `market-pass` | `subpackageMember/market/pass/index` | S | **Keep** | Pass detail. |
| 通行证订单 | `L12Passes` · `market-pass-order` | `subpackageMember/market/pass-order/index` | S | Merge → `order-detail` | One order detail. |
| 城瘾30天通行证 | `L12Passes` · `market-membership` | `subpackageMember/market/membership/index` | S | Merge → `market` | 30-day pass is a product in the store. |
| 游戏主题库 | `L12Passes` · `market-library` | `subpackageMember/market/library/index` | H | Merge → `market-pass` | Included-games list is a section of the pass. |
| 领取礼品 | `L12Passes` · `market-gift` | `subpackageMember/market/gift/index` | S | **Keep** | Gift redemption landing (links). |
| 通行证 | `L12Passes` · `pass-reveal` | `subpackagePass/reveal/index` | C | **Keep** | Ceremony. |
| 我的参与 | `L12Passes` · `participation-list` | `subpackageMember/mycanyu/mycanyu` | S | Merge → `ticket-wallet` | 我的参与 = past segment of 票夹. |
| 参与详情 | `L12Passes` · `participation-detail` | `subpackageMember/mycanyuinfo/mycanyuinfo` | S | Merge → `ticket-detail` | Ticket detail in past state. |
| 我的订单 | `L13Orders` · `order-list` | `subpackageMember/order/order` | S | **Keep** | 我的 › 订单. |
| 订单详情 | `L13Orders` · `order-detail` | `subpackageMember/orderinfo/orderinfo` | S | **Keep** | Order. |
| 取消并退款 | `L13Orders` · `refund` | `app-only (order action)` | S | **Keep** | Sheet. |
| 票夹 | `L13Orders` · `ticket-wallet` | `subpackageMember/signup/index` | S | **Keep** | 票夹: tickets, coupons, past. |
| 入场码 | `L13Orders` · `ticket-detail` | `subpackageMember/signupInfo/signupInfo` | H | **Keep** | The one 出示码 sheet (ticket, coupon, node, club group). |
| 优惠券 | `L13Orders` · `coupon-wallet` | `subpackageMember/coupon-wallet/index` | S | Merge → `ticket-wallet` | Segment of 票夹. |
| 出示核销码 | `L13Orders` · `coupon-detail` | `subpackageMember/coupon-qr/index` | S | Merge → `ticket-detail` | One 出示码 sheet. |
| 我发布的优惠券 | `L13Orders` · `published-coupons` | `subpackageMember/coupon/coupon` | S | Merge → `club-workbench` | Issuer tool, not a player page. |
| 我的发票 | `L14Wallet` · `invoice-list` | `subpackageMember/invoice/index` | S | **Keep** | 我的 › 订单 › 发票. |
| 申请开票 | `L14Wallet` · `invoice-apply` | `subpackageMember/invoice-apply/index` | S | **Keep** | Sheet. |
| 发票详情 | `L14Wallet` · `invoice-detail` | `subpackageMember/invoice-detail/index` | S | **Keep** | Invoice. |
| 发票抬头 | `L14Wallet` · `invoice-titles` | `subpackageMember/invoice-titles/index` | S | Merge → `invoice-apply` | Picker inside the apply sheet. |
| 发票抬头 | `L14Wallet` · `invoice-title-edit` | `subpackageMember/invoice-title-edit/index` | S | Merge → `invoice-apply` | Step inside the apply sheet. |
| 积分明细 | `L14Wallet` · `points-history` | `subpackageMember/points-history/index` | S | Merge → `growth` | Points ledger is a section of 成长. |
| 提现记录 | `L14Wallet` · `withdraw-history` | `subpackageMember/tixianjilu/tixianjilu` | S | Merge → `earnings` | Section of 收益. |
| 提现 | `L14Wallet` · `withdraw-apply` | `subpackageMember/tixian/tixian` | S | Merge → `earnings` | Sheet from 收益. |
| 个人资料 | `L15Account` · `profile-edit` | `pages/gerenziliao/gerenziliao` | S | **Keep** | Edit profile. |
| 裁剪 | `L15Account` · `crop` | `pages/crop/index` | S | Merge → `profile-edit` | System photo picker + crop step. |
| 个人主页 | `L15Account` · `user-profile` | `pages/userinfo/userinfo` | H | **Keep** | The one profile page (self and others). |
| 关注与粉丝 | `L15Account` · `follow-list` | `app-only` | S | **Keep** | 关注与粉丝. |
| 参与人信息 | `L15Account` · `address-list` | `pages/address/address` | S | **Keep** | 参与人信息. |
| 参与人信息 | `L15Account` · `address-edit` | `pages/addressinfo/addressinfo` | S | Merge → `address-list` | Edit sheet. |
| 设置 | `L15Account` · `settings` | `pages/shezhi/shezhi` | S | **Keep** | 设置. |
| 关于 | `L15Account` · `about` | `pages/shezhi/about/index` | S | **Keep** | 关于 (+ legal links). |
| 营销消息与优惠券 | `L15Account` · `marketing` | `pages/shezhi/marketing/index` | S | Merge → `settings` | Section of 设置 › 通知. |
| 隐私保护 | `L15Account` · `privacy` | `pages/privacy/index` | S | **Keep** | 隐私 (nearby visibility, blocked, DM privacy, export). |
| 用户服务协议 | `L15Account` · `legal` | `pages/agreement/index` | S | Merge → `about` | Agreement is a link row in 关于. |
| 账号注销 | `L15Account` · `deregister` | `pages/deregister/index` | S | **Keep** | Account deletion (App Review 5.1.1(v)). |
| 我的角色卡 | `L16Growth` · `character` | `subpackageMember/character/index` | H | Merge → `roam-passport` | Character card on the passport header (see Q5). |
| 本局计分 | `L16Growth` · `orient-score` | `subpackageMember/orient-score/index` | H | Merge → `journey-report` | Score is a section of the run result. |
| 收集册 | `L16Growth` · `badges` | `subpackageP3/pages/badge-wall/index/index` | H | **Keep** | 收集册: badges / stamps / objects. |
| 徽章 | `L16Growth` · `badge-3d` | `subpackageP3/pages/badge-3d/index` | C | **Keep** | RealityKit badge viewer. |
| 成长中心 | `L16Growth` · `growth` | `subpackageP3/pages/growthcenter/index/index` | H | **Keep** | 成长 (level, points ledger). |
| 完整排行榜 | `L16Growth` · `leaderboard` | `subpackageP3/pages/growthcenter/leaderboard/index` | S | **Keep** | Leaderboard. |
| 视频悬赏 | `L16Growth` · `video-bounty` | `subpackageA/pages/video-bounty/index` | S | ~~Drop~~ | Video creator bounty; follows the owner's creator + recap-video cuts (see Q4). |
| 收集册 | `L16Growth` · `collection-book` | `app-only` | H | Merge → `badges` | Same title 收集册; one page. |
| 举报 | `L16Growth` · `report` | `app-only` | S | **Keep** | Report sheet. |
| 我的举报 | `L16Growth` · `report-list` | `subpackageMember/report-mine/index` | S | **Keep** | 反馈记录: 举报 / 申诉 / 投诉 segments. |
| 举报进度 | `L16Growth` · `report-detail` | `subpackageMember/report-detail/index` | S | **Keep** | Case detail. |
| 投诉与建议 | `L16Growth` · `complaint` | `subpackageMember/complaint/index` | S | Merge → `report-list` | Segment + compose sheet. |
| 我的申诉 | `L16Growth` · `appeal` | `subpackageMember/appeal-mine/index` | S | Merge → `report-list` | Segment. |
| 邀请记录 | `L16Growth` · `invite` | `subpackageMember/myinvite/myinvite` | S | **Keep** | 邀请 (records + earnings). |
| 我的项目 | `L17Topics` · `my-projects` | `subpackageA/pages/myproject/index` | S | **Keep** | 我的 › 创作 hub (projects, templates). |
| 项目主页 | `L17Topics` · `project-detail` | `app-only` | H | Merge → `topic-detail` | Owner's view of the same topic page. |
| 城瘾玩法 | `L17Topics` · `info-guide` | `subpackageA/pages/infomation/infomation` | S | **Keep** | Help / 玩法 guide. |
| 玩法详情 | `L17Topics` · `info-detail` | `subpackageA/pages/infomationdetail/infomationdetail` | S | **Keep** | Guide article. |
| 账户收益 | `L17Topics` · `earnings` | `subpackageA/pages/assetcenter/earnings/index` | S | **Keep** | 收益 (detail, analysis, withdraw). |
| 收益明细 | `L17Topics` · `income-detail` | `subpackageA/pages/assetcenter/income-detail/income-detail` | S | Merge → `earnings` | Section. |
| 分析 | `L17Topics` · `earnings-analysis` | `subpackageA/pages/assetcenter/analysis/index` | S | Merge → `earnings` | Chart section. |
| 玩法 | `L17Topics` · `template-detail` | `pages/templatedetail/templatedetail` | H | Merge → `topic-template-detail` | Three template-detail pages → one. |
| 主题模板 | `L17Topics` · `topic-preview` | `pages/templatedetail/topic-preview/index` | H | Merge → `topic-template-detail` | Three template-detail pages → one. |
| 主题模板 | `L17Topics` · `topic-template-detail` | `pages/templatedetail/topic-detail/index` | H | **Keep** | Template detail (creator). |
| 模板货架 | `L17Topics` · `template-shelf` | `pages/template/index` | S | Merge → `my-projects` | Same MP source as template. |
| 主题详情 | `L17Topics` · `topic-detail` | `pages/topic/index/index` | H | **Keep** | Topic detail (cover, story, tickets). |
| 主题 | `L17Topics` · `topic-tickets` | `pages/topic/catalog/index` | S | Merge → `topic-detail` | Tickets section. |
| 我的模板 | `L17Topics` · `my-templates` | `subpackageMember/mytemplate/mytemplate` | S | Merge → `my-projects` | Segment of 创作. |
| 创建节点玩法 | `L18Publish` · `publish-template` | `pages/publish/template-intro/index` | S | **Keep** | Creator flow. |
| 编辑玩法模板 | `L18Publish` · `template-editor` | `pages/publish/templateadd/templateadd · pages/publish/temp/index` | S | **Keep** | Creator flow (map step inside). |
| 发布活动 | `L18Publish` · `publish-activity` | `pages/publish/activity/index` | S | **Keep** | The one publish-activity flow. |
| 发布主题 | `L18Publish` · `publish-topic` | `pages/publish/topicadd/topicadd` | S | **Keep** | Create / edit topic. |
| 编辑主题 | `L18Publish` · `project-edit` | `app-only` | S | Merge → `publish-topic` | Edit mode of the same form. |
| 地图模式 | `L18Publish` · `publish-map` | `app-only` | H | Merge → `template-editor` | Map step. |
| 确认终价 | `L18Publish` · `topic-pricing` | `pages/topic/pricing/index` | S | **Keep** | Creator pricing. |
| 合作方 | `L18Publish` · `topic-pricing-partner` | `pages/topic/pricing/partner/index` | S | ~~Drop~~ | Merchant/coop partner pricing; merchant center is hidden in Release. |
| 主题 | `L18Publish` · `topic-merchant-info` | `pages/topic/merchantinfo/merchantinfo` | S | ~~Drop~~ | Release-hidden (PlayerLaunch.merchantCenterPages). |
| 商家报名 | `L18Publish` · `topic-merchant-apply` | `pages/topic/merchantapply/index` | S | ~~Drop~~ | Release-hidden (PlayerLaunch.merchantCenterPages). |
| 导入游戏 | `L18Publish` · `game-import` | `app-only` | C | **Keep** | Owner's HTML games import (see Q7). |
| 城市大富翁 | `L19Games` · `monopoly` | `app-only` | C | **Keep** | City Monopoly board. |
| 城市迷雾 | `L19Games` · `city-fog` | `app-only` | C | **Keep** | Mist fog game. |
| 城市定向 | `L19Games` · `orienteering` | `app-only (play session)` | C | **Keep** | Orienteering world = the play HUD for a live run. |
| 导航 | `L19Games` · `play-nav` | `app-only` | H | Merge → `orienteering` | Navigation is the map inside the play HUD. |
| 主题 | `L19Games` · `theme-picker` | `app-only` | C | Merge → `theme-editor` | One 外观 sheet. |
| 外观 | `L19Games` · `theme-editor` | `app-only` | C | **Keep** | 外观 sheet (per-topic look). |
| 圣诞寻树 | `L19Games` · `xmas-intro` | `app-only` | C | Merge → `journey-xmas` | Same seasonal game. |
| 圣诞寻树 | `L19Games` · `xmas-hunt` | `app-only` | C | Merge → `journey-xmas` | Same seasonal game. |
| 玩法 | `L20Play` · `play-kit` | `pages/playkit/index/index (placeholder)` | H | ~~Drop~~ | Practice kits are preview-only in code; MP page is a placeholder that reLaunches home. |
| 到达核验 | `L20Play` · `play-arrive` | `app-only` | H | Merge → `orienteering` | Arrival check is a step/sheet of the live run (/api/play/arrive). |
| 扫码到达 | `L20Play` · `play-scan` | `app-only` | S | Merge → `scan-entry` | One scanner. |
| 拍照证明 | `L20Play` · `play-proof` | `app-only` | H | Merge → `orienteering` | Photo proof is a sheet of the live run. |
| 领队台 | `L20Play` · `play-lead` | `app-only` | H | Merge → `team-detail` | Leader tools = team-detail in leader mode. |
| 体感小游戏 | `L20Play` · `play-sensor` | `app-only` | C | ~~Drop~~ | Preview-only sensor mini-game; no live flow. |
| 商家 | `L20Play` · `play-merchant` | `pages/play/merchant/index` | H | **Keep** | Merchant shown during play (player-facing). |
| 自由探索 | `L20Play` · `play-circle` | `pages/play/circle/index` | H | **Keep** | 自由探索. |
| 开始漫游 | `L20Play` · `play-hub` | `pages/play/index` | H | Merge → `roam-start` | Both are 开始漫游. |
| 本局回顾 | `L20Play` · `play-recap` | `app-only` | H | Merge → `journey-report` | Story recap is a section of the run result (9:16 export already removed). |
| 自由探索 | `L20Play` · `fe-play` | `app-only` | H | Merge → `play-circle` | Duplicate 自由探索. |
| 自由探索权益 | `L20Play` · `free-explore` | `subpackageMember/free-explore/index` | S | Merge → `market-pass` | Free-explore entitlement is part of the pass. |
| 地点挑战 | `L20Play` · `poi-challenge` | `pages/play/poi-challenge/index` | H | **Keep** | 地点挑战. |
| 玩法 | `L20Play` · `playkit-holder` | `pages/playkit/index/index (placeholder)` | S | ~~Drop~~ | Placeholder page. |

### 4.2 `App/` mini-program host routes with no native page id — player-facing (8)

| Page | Route | Source | Class | Proposal | Reason |
|---|---|---|---|---|---|
| 商家主页 | `App` · MP host | `pages/merchant/profile/index` | H | **Keep** | Public merchant page; player-visible (PlayerLaunch.playerVisibleMerchantPages). Needs a native page id. |
| 俱乐部搜索 | `App` · MP host | `pages/talent/search/index` | S | Merge → `search` | One search (scope 俱乐部). |
| 模板详情 v2 | `App` · MP host | `pages/templatedetail2/templatedetail2` | H | Merge → `topic-template-detail` | Fourth template-detail page → one. |
| 简单发布 | `App` · MP host | `pages/publish/simple/index` | S | Merge → `publish-activity` | One publish flow. |
| publishkit (placeholder) | `App` · MP host | `pages/publishkit/index/index` | S | ~~Drop~~ | Placeholder; MP reLaunches home. |
| 优惠券详情 | `App` · MP host | `subpackageMember/couponInfo/couponInfo` | S | Merge → `ticket-detail` | One 出示码 sheet. |
| 报名详情 2 | `App` · MP host | `subpackageMember/signupInfo2/signupInfo2` | S | Merge → `ticket-detail` | Ticket detail variant. |
| 时间胶囊 | `App` · MP host | `subpackageTools/capsule/index` | H | Merge → `tools-monthly-recap` | Card in 回顾; not in MP app.json. |

### 4.3 `App/` merchant center / coop routes (36) — out of the player sitemap

Already hidden in Release by `PlayerLaunch.merchantCenterEnabled == false` (they land on 首页). All class **S**.
Proposal: **Drop from the player sitemap**; keep the code behind the flag until the owner decides where merchants live
(Q9). Not counted in the proposed 98.

`pages/coop/finance/index` · `pages/coop/invite-detail/index` · `pages/coop/invite/index` · `pages/coop/list/index` · `pages/coop/nearby/index` · `pages/coop/settlement-detail/index` · `pages/coop/withdraw/index` · `pages/coop/withdraw/records/index` · `pages/merchant/aftercare/detail/index` · `pages/merchant/aftercare/index` · `pages/merchant/apply/index` · `pages/merchant/citynode/create/index` · `pages/merchant/citynode/index` · `pages/merchant/coop-center/index` · `pages/merchant/crm-campaigns/index` · `pages/merchant/customer/detail/index` · `pages/merchant/customer/index` · `pages/merchant/decor/ai-npc/index` · `pages/merchant/decor/coop-setting/index` · `pages/merchant/decor/gallery/index` · `pages/merchant/decor/index` · `pages/merchant/decor/perks/index` · `pages/merchant/game-node/index` · `pages/merchant/index/index` · `pages/merchant/ledger/batch-detail/index` · `pages/merchant/ledger/index` · `pages/merchant/ledger/order-detail/index` · `pages/merchant/marketing/ai-insight/index` · `pages/merchant/marketing/index` · `pages/merchant/predict/index` · `pages/merchant/relation` · `pages/merchant/relation/index` · `pages/merchant/reviews/index` · `pages/merchant/team/index` · `pages/merchant/verify-records/index` · `pages/topic/settlement/index`

MP pages with no iOS route at all: `pages/merchant/bundle-reservations/index`, `pages/merchant/payout-account/index`
(merchant, out of scope).

## 5. Pages the owner has already dropped (12-19)

From `whats-new.js` (12-19 owner feedback rounds 1 and 2, proto/integrated-1218). None of these has a native page id or
an `App/` route on `qa/parity-1219` (checked: `station-legend`, `year-review`, `sc-clip`, `creator-page`,
`walk-record`, `mini-template`, `template-fork` — no hits in `CheinUI`, `App`, `Core`). They are **not** in the
proposed sitemap and must not be ported.

| Dropped | Proto pages | What else went with it |
|---|---|---|
| Creators · mini templates (创作者 · 迷你模板) | `mini-template`, `walk-record`, `template-fork`, `creator-page` | Their entry rows; 发布 / 我的 / 主题详情 back to pre-12-18 layout; 我的城市收藏 entry moved to the top of 收集册. |
| 2026 year review (2026 城市年报) | `year-review` | Its row on 月度回顾. |
| Recap video (回顾视频 9:16) | `sc-clip` (做一段回顾片) + its share sheet | Every 9:16 / story / vertical export: stamp and diary share = one 3:4 image; game recap ends with 回到本局结果 / 再看一遍; club activity share = 3:4 image. |
| Local Legend (常客) | `station-legend` | The 常客 row on `poi-detail`, registry and index rows, two open questions. (The 常客 half-rent rule inside City Monopoly is a game rule, not this page.) |

Related cut in this proposal that follows the same direction: `video-bounty` (Q4).

## 6. Open questions for the owner

1. **消息 placement.** Proposed: toolbar button with unread badge on 首页 and 俱乐部 (keeps 4 content tabs + search).
   Alternative (Telegram): 消息 as a tab, with 俱乐部 + 帖文 merged into one 社区 tab. Which?
2. **发布 leaves the tab bar.** The MP has 发布 as tab 3; R2 forbids an action tab. OK to move creation to a **+** on
   俱乐部 and 我的 › 创作?
3. **One play HUD?** `roam-session` (free roam) and `orienteering` (live run) are kept as two C screens. Should all games
   (roam, orienteering, monopoly, fog, xmas) share one HUD frame with per-game content?
4. **video-bounty (视频悬赏)** — proposed drop, in line with the creators and recap-video cuts. Confirm?
5. **Character card (我的角色卡)** — merged into the passport header. Or keep it as its own page?
6. **club-ai-plan (AI 策划)** — keep for launch, or hide until AIGC filing (备案) is done?
7. **game-import (导入游戏)** — player-visible, creator-only, or Debug-only?
8. **L07 Discord model (14 pages)** — fold into clubs + chat, and drop calendar, channel categories and per-server
   profile. Confirm the server metaphor is gone?
9. **Merchant center / coop (36 `App/` routes + 4 native)** — remove from the iOS binary (separate merchant app / web
   console) or keep hidden behind the flag?
10. **开局大厅 (journey-seats) → team-detail lobby state, 同行邀请 (journey-landing) → team-join.** Same page for both
    invite flows OK?
11. **帖文** is a dock tab today; proposed as a segment of 俱乐部. OK?
12. **Seasonal 圣诞寻树** — keep the page after the season (archive), or remove with the season?
13. **One 出示码 sheet** for ticket, coupon, POI node and club group code (`ticket-detail`). Any of these need its
    own page (e.g. merchant staff scanning flow)?

## 7. Method and limits

- The inventory is every `CheinPageSpec` id (218, no duplicates across lanes) plus every mini-program path that
  `App/MPReviewedPageScreen.swift` can open (168) minus those already covered by a native id's source.
- Source mapping uses `CheinSessionPage.path(for:)` where it exists; otherwise the page title matched to the MP
  page's `navigationBarTitleText`. Pages with no MP counterpart are `app-only`.
- Reachability in the shipped shell was not walked screen by screen; some `app-only` pages may be prototype-only today.
- Proposal only. Implementation (tab bar to `TabView`, page merges) needs separate approved lanes.
