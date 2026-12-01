# G8-pages · club group (俱乐部详情 · 俱乐部 tab 列表与通票卡)

Source of truth: `chengyinhub-xcx` @ `origin/feature/wave2-integrated-1130` (paths relative to it). App paths relative to the
repo root, line numbers after this lane's commits. Verdicts: SAME · NATIVE-EQUIVALENT (why) · FIX fixed (what) · FIX blocked (why).
Copy changes go through `tools/g8_pages_strings/club.json` → `Resources/Localizable.xcstrings` (+ the mirrored
`Resources/ClubActivityOverviewLocalizations.fragment.json`). One string lives in another table and was edited in place:
`Resources/ClubMemberWelcome.xcstrings` `welcome.posts.unknown`. Contract check: `Tests/ContractChecks/test_g8_pages_club.py`.
Owner/admin panels (管理 tab workbench, 设置 sheet, governance, settlement) are out of scope except their entry on the page.

## 俱乐部详情 (pages/club/detail/index → App/ClubDetailView.swift)

Look/theme: no play look; platform `theme-dark` for players, `theme-merchant` (light) for a merchant viewer
(detail wxml:1). App: `cyPushedChrome(domain: viewerDomain)` + `CYDomainPalette(viewerDomain)` tint (ClubDetailView.swift:449,
546-548), `.merchant` when the account's effective role is merchant (:52-54). SAME.

### Header / hero

| MP | App | verdict |
|---|---|---|
| Theme `theme-dark` / `theme-merchant` by viewer (detail/index.wxml:1) | `viewerDomain` → `cyPushedChrome` / tint (ClubDetailView.swift:52-54, 449, 546-548) | SAME |
| Custom nav bar: back (`goBack`, falls back to 发现) (wxml:9-16, js:3665) | System navigation bar and back / edge swipe (ClubDetailView.swift:546) | NATIVE-EQUIVALENT: system back + interactive pop gesture replace `cy-nav-bar` |
| No title in the custom bar (json title 俱乐部) | Inline title empty until the hero scrolls away, then the club name (ClubDetailView.swift:88-91, 446) | NATIVE-EQUIVALENT: inline bar title appears on scroll (iOS large-header pattern) |
| Gear 打开设置 for `isOwner \|\| canUseManageTab` (wxml:12-14) | Toolbar `gearshape` for owner / manage grant (ClubDetailView.swift:460-468) | SAME (entry only; sheet out of scope) |
| Cover `club.cover` or `club_cover_default.png`, 160 px band (wxml:34-41) | `ClubDetailCover` with `MPAsset.BannerCover.clubCoverDefault`, 160 pt (ClubDetailView.swift:816-820) | SAME |
| Logo `club.logo \|\| /images/d_logo.png` left of the name (wxml:47-50) | `ClubDetailCover(source: club.logo … fallback: MPAsset.BrandLogo.dLogo)` (ClubDetailView.swift:822-828) | SAME |
| Name (wxml:52-53) | `ClubName(value: club.name).font(.title2.bold())` (ClubDetailView.swift:831) | SAME |
| Share: native `open-type="share"` at the right of the name row; card title `name \|\| 城瘾俱乐部`, image cover/logo, path `club/detail?id=` (wxml:57-59, js:3708-3760) | `ClubHeaderShareButton` in the trailing toolbar (ClubDetailView.swift:458) | NATIVE-EQUIVALENT: iOS share sheet from the bar (ShareLink) replaces the WeChat forward button |
| Meta row 1: `tab-club` icon + 「类型 · N 名成员」, type falls back to 城市探索 (wxml:70-73, js:556-561) | `metaLine` (ClubDetailView.swift:802-808, 836-841) | FIX fixed: a club without a type now reads 城市探索 (`club.detail.typeFallback`) instead of dropping the type |
| Meta row 2: lock/check + 公开加入 / 需审核加入 (wxml:75-79) | `Label(joinPolicyKey…, "lock" / "checkmark.circle")` (ClubDetailView.swift:842-848) | SAME |
| 申请未通过：{reason} for a declined applicant (wxml:82) | `club.membership.rejectedReason` line (ClubDetailView.swift:922-929) | SAME |
| No role / joined / pending tag in the header | `statusTags` drew 创建者 / 已加入 / 等待主理人审核 / 你是俱乐部管理员 | FIX fixed: role tags off (`showsRoleTags`, ClubDetailView.swift:904-910); pending stays the greyed capsule |
| No member faces in the header (members are on 概览) | Header face pile 「X 和其他 N 人」 | FIX fixed: `people: []` (ClubDetailView.swift:581-582) |
| No invite button in the header; 邀请成员 › is in the 概览 成员 head for owner/admin (wxml:257-261) | `ClubHeaderInviteButton` full-width under the header | FIX fixed: moved to the 成员 section header as 邀请成员 › (ClubDetailView.swift:305-323) |
| 进入群聊 removed from the header (wxml:83-84) | Not in the header | SAME |

### Join states and membership actions

| MP | App | verdict |
|---|---|---|
| Guest: 加入 first asks to sign in (`ensureLoginFor`, js:2738) | Guest capsule runs the root sign-in (ClubActionPanel.swift:303-312) | SAME |
| 未加入 · 公开团: floating capsule 「加入」, only on 概览, not for owner/joined (wxml:1033-1041) | `floatingJoin` on 概览 only (ClubDetailView.swift:609-620); capsule label `club.detail.join.capsule` (ClubActionPanel.swift:237-241, 459-461) | FIX fixed: label 加入俱乐部 → 加入 |
| 公开团: tap sends `/api/club/join` at once, no confirm (js:2758) | `confirmationDialog` 加入这个俱乐部？ before the write | FIX blocked: write-confirmation is pinned by `ClubActionFlowTests.testJoinRequiresConfirmationAndUsesServerMembership`; dropping it needs the lead/owner |
| 需审核团: 申请加入 → modal 申请加入 / 给主理人说一句吧，比如你是谁、想跟哪种局（必填，60 字内）。 / placeholder 朋友推荐来的，想跟一次夜行 / 提交申请 (js:2742-2756) | `applyForm` sheet with the same prompt, placeholder, 提交申请 (ClubActionPanel.swift:402-440) | NATIVE-EQUIVALENT: form sheet with a toolbar submit replaces the editable modal |
| Empty note → 请先写一句申请留言 (js:567-573) | 提交申请 disabled while empty (ClubActionPanel.swift:432-438) | NATIVE-EQUIVALENT: disabled confirmation instead of a re-opened modal |
| Note over 60 → 申请留言最多 60 字 (js:569-572) | Footer `club.application.messageTooLong` (ClubActionPanel.swift:416-421) | FIX fixed: 请缩短留言后再确认。 → 申请留言最多 60 字 |
| 申请已提交 / 等待审核。通过后才能查看成员名单和使用成员功能。 modal (js:2766-2770) | Inline `club.detail.applySubmitted` in the bottom bar (ClubActionPanel.swift:256-259) | FIX fixed: MP copy (was 已完成，下方显示你当前的成员状态。) |
| 申请中 (`myJoinStatus 0`): greyed disabled 等待主理人审核 capsule (wxml:1036) | Disabled prominent capsule `club.membership.pending` (ClubActionPanel.swift:356-361) | SAME |
| 被拒 (`myJoinStatus 2`): 重新申请 (wxml:1039) | `club.action.reapply` (ClubActionPanel.swift:462-464) | SAME |
| 已加入 / 主理人: no capsule (wxml:1033) | `floatingHasContent` false (ClubActionPanel.swift:387-395) | SAME |
| 加入成功: capsule turns green ✓ 已加入, then the welcome sheet (js:2776-2789) | Joined chip + success haptic, then `ClubMemberWelcomeHost` (ClubActionPanel.swift:535-541, ClubDetailView.swift:520-526) | NATIVE-EQUIVALENT: system haptic + status chip replace the CSS morph |
| 加入失败: toast `res.msg \|\| 加入失败` (js:2791-2795) | 请求未被接受。 + server message inline (ClubActionPanel.swift:267-269) | NATIVE-EQUIVALENT: server message shown verbatim inline in the bar |
| 封禁 / 需要通票 states: the MP detail page has none (ban appeal is the owner/admin 治理与安全 row) | None | SAME |
| Merchant viewer may join (wxml:63-64) | `ClubActionAvailability` lets merchants join (Core/ClubActionContracts.swift) | SAME |
| 退出 text link at the end of meta row 2, joined non-owner, every tab (wxml:81) | 退出俱乐部 destructive row under the header on 帖文/活动 (ClubDetailView.swift:588-594) and the page-end red row on 概览 (:427-436) | NATIVE-EQUIVALENT: Settings-style destructive row + system confirmation, reachable on every tab |
| 退出确认: 退出「name」？ / 重新进来时，{rejoin}。 / three consequences / 退出俱乐部 (utils/danger-actions.js:41-55, js:3044-3057) | `confirmationBody` (ClubActionPanel.swift:192-200) | FIX fixed: dropped the extra 确定退出此俱乐部？… sentence, added 重新进来时，…。, three rows |
| Alt 只关掉群聊提醒 → toast 在群聊右上角可以关掉消息提醒 (danger-actions.js:53, js:3661-3663) | Dialog button + alert (ClubActionPanel.swift:172-188) | FIX fixed |
| Done: 已退出俱乐部 / 想回来的话，{rejoinHint}。; failure 退出失败 / 网络异常，请重试 (danger-actions.js:54, js:3058-3069) | Success haptic, page re-reads as non-member; failure only a warning haptic on the 概览 page-end row | FIX blocked: the page-end row unmounts with the readback, so a done/failed notice needs a page-level host (ClubDetailView restructuring beyond this lane) |

### Tabs

| MP | App | verdict |
|---|---|---|
| `cy-tabs` 帖文 / 活动 / 概览 (+ 管理 for governors) (js:91-95, 3685-3691) | `ClubDetailTabPolicy.tabs` (Core/ClubDetailTabs.swift:57) + `ClubDetailTabBar` segmented Picker (ClubDetailTabBar.swift:1-53) | NATIVE-EQUIVALENT: system segmented control (menu at accessibility sizes) |
| Every entry opens on 概览 (js:3667-3675) | `defaultTab = .overview` (Core/ClubDetailTabs.swift:59) | SAME |
| `postId` link lands on 帖文 and scrolls to it (js:2063) | `focusPostID` → `.posts` (ClubDetailView.swift:110) | SAME |

### 帖文 tab

| MP | App | verdict |
|---|---|---|
| `cy-club-pinned-notice` 公告 (wxml:97) | 公告 · 新人先看 section (ClubCommunityViews.swift:437-450) | SAME |
| Composer pill gate `canSeeMembers && (memberPostAllowed != 0 \|\| owner \|\| admin \|\| moderator)` (wxml:100) | `canCompose` (ClubCommunityViews.swift:395-396; server enforces memberPostAllowed) | SAME |
| Pill: my avatar, nickname (城瘾玩家), 有什么新鲜好玩的分享吗？, image/pin/flag icons (wxml:101-112) | Pencil glyph + 有什么新鲜好玩的分享吗？ + photo glyph (ClubCommunityViews.swift:627-648) | FIX blocked: the viewer's avatar/nickname are not inputs of `ClubCommunityFeedView`, which is shared with the 发现 帖文 sub-lane |
| Post card actions + moderation 编辑/置顶/历史/删除/举报 (wxml:117-135) | Shared post card actions and menu (ClubCommunityViews.swift:800-890) | SAME |
| Comments: 还没有评论，来抢沙发 · 评论加载失败 · 写评论… · 发送 (wxml:136-151) | Discussion view, `club.community.noComments` (ClubCommunityViews.swift:1016) | SAME |
| First read skeleton 正在加载帖文 (wxml:155) | `CYSkeleton(.feedCard, club.community.loading)` (ClubCommunityViews.swift:413) | SAME |
| Error 帖文加载失败 + 重试 (wxml:156) | `club.community.postsFailed` + 重试 (ClubCommunityViews.swift:420-432) | SAME |
| Empty 暂无帖文, sub 入会后可发布 when the viewer cannot post (wxml:157) | `club.community.empty` + `emptyJoinHint` (ClubCommunityViews.swift:613-621) | SAME |
| Scroll to bottom loads older posts (js:2070) | Load-more row on appear (ClubCommunityViews.swift:464-473) | SAME |
| `enablePullDownRefresh` | `.refreshable` (ClubCommunityViews.swift:497) | NATIVE-EQUIVALENT: system pull-to-refresh |

### 活动 tab

| MP | App | verdict |
|---|---|---|
| 「发布 +」 link for owner / `canManageActivities` (wxml:204-208) | 发布主题 row with plus (ClubDetailView.swift:179-187) | NATIVE-EQUIVALENT: list row with the same target (aria label is 发布主题) |
| Skeleton while first loading (wxml:201) | `activityLoading` skeleton (ClubPublicActivityListView.swift:255-258) | SAME |
| Cover `imgUrl \|\| route_free_cover.png` (wxml:168-169) | `MPAsset.BannerCover.routeFreeCover` (ClubActivityListContent.swift:60-68) | SAME |
| Tag 「周X M月D日, HH:mm · 未开始 / 已开始」 on the cover (wxml:170, js:308-336) | Status label + time line under the cover (ClubActivityListContent.swift:70-90) | FIX fixed: 招募中 / 进行中 → 未开始 / 已开始; stacked layout NATIVE |
| Status source: server `ended`, start = `nextSessionStart \|\| startDate` (js:311-317) | `endDate < now`, start = `startDate` (Core/ClubActivityOverview.swift:73-78) | FIX blocked: `ClubActivityRow` is the Core row model shared with the governance calendar; changing its status source needs Core + CoreTests changes outside this page lane |
| Name; 「地点 · 类别」 (address falls back to 城瘾; 自由探索 / 城市定向) (wxml:172-174) | Name, address label, category line (ClubActivityListContent.swift:82-108) | NATIVE-EQUIVALENT: separate secondary lines; same facts |
| Three stats 已报名 / 节点 / 路线 (km), only non-zero (wxml:176-188, js:323-339) | `stats` (ClubActivityListContent.swift:121-125) | FIX fixed: 站点 → 节点 |
| No start countdown | 距开始 mm:ss inside the last hour (ClubActivityListContent.swift:91-104) | NATIVE-EQUIVALENT: owner design pass P2 system timer text on the same start fact |
| 更多 → 举报活动 for members on others' activities (wxml:195-197, js:2931-2942) | No report on the public list | FIX blocked: the report flow needs a governance topics snapshot (`ClubActivityReportSource`, Core/ClubActivityReportSelection.swift) that the public topic reader does not carry |
| Merchant 邀约承接 (wxml:189-191) | Hidden in Release (`PlayerLaunch.merchantCenterEnabled`, ClubDetailView.swift:189-191) | FIX blocked: owner Release gate (merchant center off) |
| 出示团码 for owner/admin/check-in (wxml:192) | `club.activity.groupCode` (ClubPublicActivityListView.swift:60-63) | SAME |
| Empty 暂时俱乐部还没有活动 + 发布主题 CTA (wxml:210) | `club.detail.events.empty` + 发布主题 (ClubPublicActivityListView.swift:107-117) | SAME |
| Error 活动列表加载失败 + 重新加载 (wxml:213) | `issueSection` (ClubPublicActivityListView.swift:270-301) | SAME |
| Ended activities hidden (js:368-374) | `filter { $0.status != .ended }` (ClubPublicActivityListView.swift:105) | SAME |
| Tap: governors → club topic-detail, others → topic page (js:3145-3155) | `openedTopicID` destination (ClubDetailView.swift:502-510) | SAME |

### 概览 tab

| MP | App | verdict |
|---|---|---|
| Opens on the introduction; no next-activity card (wxml:224-225) | `overviewNextActivity` card above the introduction | FIX fixed: unmounted (ClubDetailView.swift:242-244) |
| Introduction `description \|\| 暂无简介` (wxml:225) | `club.noIntroduction` (ClubDetailView.swift:247-252) | SAME |
| Facts 主理人 / 俱乐部类型 / 所在城市, missing → — (wxml:229-243) | `ClubOverviewFacts` (ClubDetailView.swift:938-990) | FIX fixed: 待补充 → — (`club.detail.factPending`); type falls back to 城市探索 |
| 俱乐部勋章 › only for owner / joined (wxml:245-250) | `ClubBadgeManagementNavigationEntry` (ClubDetailView.swift:259) | FIX fixed: gated on `isOwner \|\| isJoined` (was any viewer with a badge host) |
| Head 成员 · N (— when unknown) (wxml:256) | Section header `club.detail.membersCount` (ClubDetailView.swift:305-311) | SAME |
| 邀请成员 › (owner/admin, share) (wxml:257-261) | `ClubInviteShareLink` 邀请成员 › in the header (ClubDetailView.swift:312-322) | FIX fixed (moved from the page header) |
| Strip: 4 avatars + 「+N」 tile (wxml:265-279) | `ClubGapMemberAvatarStrip` (ClubDetailView.swift:262-266) | SAME |
| 「+N」 expands the member list (js `expandMembers`) | 查看全部成员 row opens the members sheet (ClubDetailView.swift:267-299) | NATIVE-EQUIVALENT: medium/large sheet instead of an in-page expansion |
| Locked 通过审核后可看成员名单 / 加入后可看成员名单 (wxml:282-284) | `club.detail.members.lockedReview` / `.locked` (ClubDetailView.swift:303) | SAME |
| 成员身份暂时无法确认，管理员工具暂不可用。 (wxml:288) | `club.detail.identityUnavailable` (ClubDetailView.swift:369-374) | SAME |
| Head 本团贡献榜 · 本周 + 「综合 ▾」 → sheet 排序方式 (wxml:309-315, js:2000-2013) | Section title + `Menu` Picker 排序方式 (ClubDetailView.swift:325-345) | FIX fixed: label 排序 → 排序方式; Menu NATIVE |
| Sort options 综合 / 里程 / 完成用时 (js:17-21) | `Sort.titleKey` (ClubDetailR8Mounts.swift:366-372) | FIX fixed: 用时 → 完成用时 |
| Rows: rank (top 3 accent), avatar, 你 / name + 我, 「N 场 · 里程 · 用时 X」, score (wxml:317-332) | `rowBody` (ClubDetailR8Mounts.swift:530-560) | SAME |
| Fold 「⋯ 中间 N 人」 (wxml:318) | `clubR8.lb.gap` (ClubDetailR8Mounts.swift:512-516) | SAME |
| 榜单加载失败 + 重试 (wxml:338) | `clubR8.lb.failed` + 重试 (ClubDetailR8Mounts.swift:496-503) | SAME |
| Empty per sort 本周还没有人产生贡献 / 跑出里程 / 跑出用时 (js:360-364) | `clubR8.lb.empty.*` (ClubDetailR8Mounts.swift:373, 504-510) | SAME |
| Locked 通过审核后可看贡献榜 / 加入后可看贡献榜 (wxml:344-346) | (ClubDetailView.swift:362-366) | SAME |
| No full-board link (the inline board is the board) | 查看贡献榜 drill-in (ClubDetailView.swift:347-353) | NATIVE-EQUIVALENT: iOS drill-down to the unfolded table behind the folded rows |
| 治理与安全 · 封禁申诉 for owner/admin (wxml:349-353) | `club.detail.safety.appeal` (ClubDetailView.swift:376-384) | SAME |
| 举报俱乐部 only for an administrator who is not the owner, inside 治理与安全 (wxml:354-355) | Was a page-end red row for every signed-in viewer | FIX fixed: row in 治理与安全 (ClubDetailView.swift:385-390); page-end report removed (:429-432) |
| No chat / IM / channel rows on the club page (wxml:83-84 comment) | 群聊 / IM 工作台 / 俱乐部频道 rows for members (ClubDetailView.swift:394-425) | FIX blocked: these rows are the app's only entry to club chat, the IM desk and channels; removing them needs an IM-list entry (other lane / owner) |

### Bottom bar, welcome sheet, page states

| MP | App | verdict |
|---|---|---|
| Join capsule hides on scroll down, returns on scroll up / top (wxml:1032-1035) | Bottom bar in the List's safe-area inset, always visible (ClubDetailView.swift:440) | NATIVE-EQUIVALENT: `.bar` material bottom inset; content scrolls above it |
| Not found / network failure: `cy-error load-failure` 出错了, no retry (wxml:21) | 俱乐部加载失败 + hint + 重试 (ClubReadScreen.swift:142-173) | NATIVE-EQUIVALENT: retry button plus pull-to-refresh |
| Signed out (401): 登录后查看俱乐部 + 登录 (wxml:23-24) | `club.detail.signIn` + 登录 (ClubReadScreen.swift:149-156) | SAME |
| Rejected / gone link: `msg \|\| 俱乐部不存在或已解散` + 返回 (wxml:26, js:2413) | `rejectionMessage` + 返回 (ClubReadScreen.swift:128-140) | SAME |
| Skeleton 正在加载俱乐部详情 (wxml:28) | `club.detail.loading` (ClubReadScreen.swift:57-58) | FIX fixed: dropped the trailing … |
| Pull-down refresh (json `enablePullDownRefresh`) | `ClubReadScreen` refreshable | NATIVE-EQUIVALENT: system pull-to-refresh |
| Welcome sheet title 欢迎加入「name」 (wxml:1045) | `welcome.titleNamed` (ClubMemberWelcomeSheet.swift:59-63) | SAME |
| 主理人说 + welcomeNote (wxml:1047-1050) | `welcome.note` section (ClubMemberWelcomeSheet.swift:70-78) | SAME |
| Item 1: 看大家的动态 only when `memberPostAllowed === 0`, else 发帖文和大家聊 (js:2810-2812) | `postingKey`; unknown read 看大家的动态 | FIX fixed: `welcome.posts.unknown` → 发帖文和大家聊 (ClubMemberWelcome.xcstrings) |
| Item 2: 报名俱乐部的局, sub 成员优先报名、成员价 ¥X; merchant 看看俱乐部的局 / 商家身份不能报名 (js:2814-2822) | `eventsStep` (ClubMemberWelcomeSheet.swift:121-150) | FIX fixed: perks moved to the sub-line joined with 、; merchant sub added |
| Item 3: 认识成员、攒贡献 (js:2823) | `welcome.overview` (ClubMemberWelcomeSheet.swift:82) | SAME |
| Footer 知道了 (secondary) / 去看活动 (primary → 活动 tab) (wxml:1059-1062) | Stacked prominent 去看活动 over borderless 知道了 (ClubMemberWelcomeSheet.swift:85-103) | NATIVE-EQUIVALENT: iOS sheet primary/secondary stack |
| Join ✓ morph motion (wxss join-float__btn--done) | `ClubJoinCelebrationMark` spring + burst + haptic (ClubJoinCelebration.swift:1-37) | NATIVE-EQUIVALENT: owner rule 3 club-joined celebration (Reduce Motion respected) |
| Shown once per account + club; approved applicants on first entry (js:2833-2844) | `ClubWelcomePresentation` seen store (Core/ClubWelcomePresentation.swift) | SAME |

## 俱乐部 tab 列表与通票卡 (pages/talent/list/index → App/ClubHomeView.swift, App/ClubDirectoryView.swift)

Look/theme: no play look; platform `theme-dark` (merchant viewer `theme-merchant`, talent/list wxml:2). App: tab root under the
player palette, merchant domain through `discoveryScope.isMerchantViewer`. SAME. The 帖文 feed itself belongs to another sub-lane;
only the club list and the pass card are compared here.

| MP | App | verdict |
|---|---|---|
| Page title 发现 (wxml:19) | `cyRootHeader(.club, titleKey: "club.tab.title")` large title 发现 (ClubHomeView.swift:164) | NATIVE-EQUIVALENT: system large title |
| Bell 站内消息 with unread badge, top-left (wxml:12-17) | Root 消息 entry supplied by the tab root (CYPlayerKit.swift:139-142) | NATIVE-EQUIVALENT: same entry in the trailing toolbar on every root |
| Top tabs 帖文 / 俱乐部, opens on 俱乐部 (wxml:27, js:70-71) | Segmented Picker, `topTab = .club` (ClubHomeView.swift:57-76) | NATIVE-EQUIVALENT: system segmented control |
| Pass card in 帖文 only, players signed in, only when a pass is on sale (wxml:31-38, js:120-128) | `MPPassExploreCard` above the feed, nil for merchants / no card (MPPassEntries.swift:35-56, ClubHomeView.swift:80) | SAME |
| Card title 「{city}通票」 only when every pass names the same city, else 城市通票 (discover-store-card.js:24-26) | `exploreCard` (MPParityPassSession.swift:91-103) | FIX fixed: one-city title now requires every pass to carry the same city |
| Meta 「N 个主题」 / 「N 种通票」; price ¥X / ¥X 起 (discover-store-card.js:27-29) | `mp.pass.store.themes` / `.kinds`, `mp.pass.store.from` (MPParityPassSession.swift:94-110) | SAME |
| Cover chips: the cheapest pass's topics, first three (discover-store-card.js:30) | Union of all passes' topics | FIX fixed: cheapest pass only (MPParityPassSession.swift:112-113; MPParityPassBindingTests updated) |
| 获取通票 → passes page (wxml:37, js:130-132) | `mp.pass.store.go` → `.passes(tab: .shop)` (MPPassEntries.swift:45, 82) | SAME |
| 创建你自己的俱乐部 + 创建俱乐部 pinned on top, hidden for merchants (wxml:61-64) | `club.tab.createPrompt` + create button (ClubHomeView.swift:96-109) | SAME |
| Create row always shown to players (server decides the limit) | Hidden at the creation limit; extra quota line (ClubHomeView.swift:96, 111-116) | FIX blocked: owner-approved quota behaviour (verify-r1 N-15) kept; needs owner decision to drop |
| Skeleton cards on first load (wxml:69) | `ClubReadScreen` skeleton rows (ClubReadScreen.swift:57-58) | SAME |
| Errors 登录后查看我的俱乐部 (登录 / 正在登录…) · 当前身份不能查看俱乐部 · 俱乐部列表加载失败 + 重试 (wxml:70) | `clubTabTitleKey` (ClubReadScreen.swift:181-185) | SAME |
| 正在更新俱乐部 while refreshing (wxml:72) | `club.tab.updating` (ClubReadScreen.swift:109-110) | SAME |
| Merchant 正在确认同城范围 / 同城范围暂未确认 + 重试 (wxml:73-74) | `localityStatus` (ClubHomeView.swift:202-222) | SAME |
| One list: created → joined → nearby; merchants nearby only, no headers (wxml:80-89) | `clubRows` owned / joined / nearby (ClubHomeView.swift:117-131) | SAME |
| Empty 还没有俱乐部 / merchant 本城还没有俱乐部 (wxml:90-91) | `playerEmpty`, `club.tab.empty.merchant` (ClubHomeView.swift:195-200, 228) | SAME |
| Card = photo card (cover full-bleed, logo, gradient) (club-card wxml:1-8) | List row with thumbnail (cover for nearby, logo otherwise) (ClubHomeView.swift:296-301) | NATIVE-EQUIVALENT: system List row with a thumbnail instead of a photo card |
| Name (club-card wxml:12) | `ClubName` headline (ClubHomeView.swift:303-305) | SAME |
| City with pin on every card (club-card wxml:8) | Place `style · city` on nearby rows only | FIX fixed: city with pin on every row, no style (ClubHomeView.swift:306-311, 398-402) |
| Data line 「N 位成员 · N 个近期团」 (club-card index.js:14-16) | Member count 「N 名成员」 line; topics as 主题 N in the tag line | FIX fixed: one data line `club.card.memberCount` + `club.tab.topicCount` (ClubHomeView.swift:312-314, 403-411) |
| 已加入 tag for joined clubs (club-card wxml:6) | 已加入 label under the row (ClubHomeView.swift:350-352) | SAME |
| Tags: club types, keywords, `tags`, 免费加入, 成员优先报名; no level (club-card index.js:24-28) | Level star + first 3 types/keywords + 免费加入 | FIX fixed: level dropped, no 3-tag cap, 成员优先报名 added (ClubTabParityViews.swift:10-17, 58-82); the separate `tags` field is not decoded by `ClubRecord` (noted, Core contract) |
| Card tap opens the club page; no join button on the card (wxml:82-87, js:622-627) | Inline 加入 / 申请加入 pill + 等待主理人审核 label | FIX fixed: pill and pending label off (`showsInlineJoin`, ClubHomeView.swift:325-357); the club page owns 加入 |
| Chevron on the card (club-card wxml:13) | Row is a button into the detail (hero zoom) (ClubHomeView.swift:283-291, 143-147) | NATIVE-EQUIVALENT: tappable List row with zoom transition |
| No club search on the page | Toolbar 查找俱乐部 → `ClubDirectoryView` (ClubHomeView.swift:166-177) | FIX blocked: extra entry pinned by UI acceptance tests (`AcceptClubTabRootTests`, `ClubTabTopTabsFlowTests` use `club.openDirectory`) |
| Page share (`onShareAppMessage` default) (js:632-650) | `R9PublicShareButton` hub link (ClubHomeView.swift:179-183) | NATIVE-EQUIVALENT: iOS share sheet in the toolbar |
| Pull-down refresh (json) | `ClubReadScreen` refreshable | NATIVE-EQUIVALENT: system pull-to-refresh |
| Directory rows (app-only page) reuse the same tag line | `ClubTabTagLine(club: club, section: .nearby)` (ClubDirectoryView.swift:190) | SAME (inherits the card tag fix) |

## For other lanes

- 帖文 feed lane (`ClubCommunityFeedView`): the club composer pill lacks the viewer's avatar + nickname (城瘾玩家) and the
  pin/flag icons (detail wxml:101-112).
- Core / governance: `ClubActivityRow` status should follow the MP `ended` flag and `nextSessionStart || startDate`
  (detail js:311-317); the public topic list cannot offer 更多 → 举报活动 without an activity-report source.
- IM lane: once 群聊 / IM 工作台 / 频道 have an entry outside the club page, the 概览 rows can go (detail wxml:83-84).
- Lead / owner: public 加入 confirmation (ClubActionFlowTests pin), creation-quota line, 查找俱乐部 toolbar entry,
  退出 done/failed notice host on 概览.

SUMMARY | 俱乐部详情 | SAME=48 | NATIVE=20 | FIXED=21 | BLOCKED=7
SUMMARY | 俱乐部 tab 列表与通票卡 | SAME=13 | NATIVE=7 | FIXED=6 | BLOCKED=2
