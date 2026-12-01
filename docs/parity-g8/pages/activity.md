# G8-pages · activity group (MP ↔ native iOS)

MP = `/home/user/chengyin/chengyinhub-xcx` @ origin/feature/wave2-integrated-1130 (read-only). App paths are relative to the repo root.
Prior flow/API parity: `docs/parity-g2/pages-player.md` § Activity pages (verified against the current tree; still holds).
Verdicts: SAME · NATIVE-EQUIVALENT (why) · FIX fixed (what) · FIX blocked (why).

Route mapping (App/MPReviewedPageScreen.swift:127-150):
- `pages/activity/list/index` → `OfficialEventsBrowserView` (MPReviewedPageScreen.swift:141-144). **Not** `ActivityBrowserView`: that view lists club/merchant `cms_activity` rows (home 附近活动 / search entries) and has no MP list-page counterpart in this group; it is left out of the tables.
- `pages/activity/detail/index` → `ActivityDetailView` (…:127-130).
- `pages/activity/baoming/baoming` → `ActivityDetailView(opensRegistrationOnLoad:true, registrationTicketID:)` → `RegistrationSheetView` (…:131-136).
- `pages/activity/official-detail/index` → `OfficialEventDetailView` (…:145-150).

## 活动列表 (pages/activity/list/index → App/OfficialEventsBrowserView.swift, App/OfficialEventComponents.swift)

Look/theme: no route look; MP platform `theme-dark` (list/index.wxml:1). App `.cyDomainScreen(.player)` (OfficialEventsBrowserView.swift:83) = player dark tokens. SAME.

| MP | App | verdict |
|---|---|---|
| Nav title 官方活动, bare chevron back, no actions (list/index.wxml:6-10) | `.cyPageTitle("official.title")` 官方活动 inline + system back (OfficialEventsBrowserView.swift:66) | NATIVE-EQUIVALENT: system NavigationStack inline title + back/edge swipe replaces cy-nav-bar |
| Deep-link back with stack depth 1 → reLaunch 首页 (list/index.js:147-150) | pushed into caller stack; no own NavigationStack (…:36) | NATIVE-EQUIVALENT: system back always has a parent in the native stack |
| cy-search 搜索活动名称或城市, hidden on 我的 (wxml:14) | `.searchable(... prompt: "official.search")` only while `bucket.isSearchable` (…:65, 182-195) | NATIVE-EQUIVALENT: `.searchable` navigation-drawer bar; same placeholder, same hide-on-我的 rule |
| Search 200 ms debounce, filters title/subtitle/city locally (js:300-326) | `OfficialEventFilter.visible` same three fields, live (Core/OfficialEventContracts.swift:312-321) | NATIVE-EQUIVALENT: same rule; SwiftUI recomputes without a bridge cost so no debounce is needed |
| cy-tabs chip 进行中 / 即将上线 / 已结束 / 我的 (js:59-62, wxml:16) | segmented `Picker` over `OfficialEventBucket` (…:45-55), keys official.bucket.* / official.tab.mine | NATIVE-EQUIVALENT: segmented control is the iOS filter-chip idiom; same 4 labels and order |
| 进行中 = status 2/3 only (`_live`, js:315) | `.live` also includes unknown status codes (Core/OfficialEventContracts.swift:240) | FIX blocked: deliberate "keep unknown rows inspectable" rule pinned by Tests/CoreTests/OfficialEventTests.swift:316-318; changing it weakens a test |
| 即将上线 = status 1; 已结束 = status ≥5 (js:316-317) | `.upcoming` status 1; `.ended` 5/6/9 (OfficialEventContracts.swift:241-242) | SAME |
| Summary row: `「kw」N 个结果` or `<tab> · 共 N 个活动`, only when list non-empty (js:329-335, wxml:23) | `official.summary.search/live/upcoming/ended/mine` only when `!visible.isEmpty` (…:111-120) | SAME |
| 我发布的 › (canPublish) and 邀约 › (`!loading && !curError`) at the end of the summary row (wxml:24-28) | toolbar trailing `summaryLinks`: 我发布的 when canPublish, 邀约 when listLoaded (…:71, 90-101) | NATIVE-EQUIVALENT: the app has no WeChat capsule, so the two secondary entries take the nav-bar trailing slot; same gating |
| `/api/official/can-publish` check per session (js:152-174) | `checkPublisherPermission` → `reader.canPublish()` (…:154-163) | SAME |
| 我的 signed-out: no-permission empty 登录后查看我的活动 + 登录 (wxml:32) | `OfficialIssueView(.unauthorized, label: official.mine.signInRequired)` + 登录 (OfficialEventComponents.swift:129, 57-60) | SAME |
| 我的 403: 当前身份不能查看这些活动 + **重试** (wxml:33) | label official.mine.forbidden, but no action for `.forbidden` | FIX fixed: `retriesForbidden` on OfficialIssueView/OfficialReadScreen, set for 我的 (OfficialEventComponents.swift:44-46,67-70; OfficialEventsBrowserView.swift:58) |
| First load: cy-skeleton feed-card ×3 (wxml:34-36) | `CYSkeleton(variant: .card)` (OfficialEventComponents.swift:142) | SAME |
| Error: cy-error 活动列表没能打开 + sub = server msg / 网络异常，请重试 + retry (wxml:37-38, js:204-211) | `official.list.loadFailed` 活动列表没能打开 + 重试 (OfficialEventsBrowserView.swift:28-31; OfficialEventComponents.swift:61-64) | FIX blocked: the server message line is not carried by the typed `OfficialReadFailure`/`OfficialScreenIssue` (Core); title + retry match |
| Empty per tab: 暂无进行中的活动 / 暂无即将上线的活动 / 暂无已结束的活动 / 还没有参与的活动, no sub (js:46-51) | `official.empty.*` same copy, no detail unless searching (…:125-131) | SAME |
| Empty glyph not-found / not-started(clock) (js:46-51) | SF Symbol sparkles / clock (…:128) | NATIVE-EQUIVALENT: SF Symbols in ContentUnavailableView replace cy-empty glyphs |
| Search empty 没有找到相关活动 / 换个关键词，或看看其他分类 (js:330-333) | `official.empty.search` + `official.searchEmptyDetail` + 清除搜索 (…:127-131, 166-180) | NATIVE-EQUIVALENT: same copy; the extra 清除搜索 button is the system "clear search" affordance of a ContentUnavailableView search state |
| Pull-down: not enabled on MP list | `.refreshable` (OfficialEventComponents.swift:161) | NATIVE-EQUIVALENT: iOS pull-to-refresh; keeps cards and shows 正在更新活动列表… |
| Refresh line 正在更新活动列表… (wxml:40-41) | `official.refreshing` 正在更新活动列表… (OfficialEventComponents.swift:128-131) | SAME |
| Card cover 4:3, fallback /images/cover-route.svg (wxml:48-53) | `QuestifyImageEntityCard` + `.fallbackArtwork(coverRoute)` (OfficialEventComponents.swift:214-255) | SAME |
| Card title + cy-badge status (variant info/success/neutral, play icon when live) (wxml:55-58, utils/activity-status.js) | `OfficialEventStatusLabel` tone/play.fill (OfficialEventComponents.swift:380-410) | SAME |
| Status 9 badge reads 已下线 (activity-status.js:23) | read 已结束 | FIX fixed: `statusKey` 9 → `official.status.offline` 已下线 (Core/OfficialEventContracts.swift:204-205; test updated Tests/CoreTests/OfficialEventTests.swift:312-313) |
| Status 0 (draft, 我的 tab) public text '' → empty badge (activity-status.js:17) | read 状态未提供 | FIX fixed: no status label when status == 0 (OfficialEventComponents.swift:220) |
| No 已暂停 line on the list card (wxml:54-72) | `Label("official.status.paused")` on every card | FIX fixed: `showsPaused: false` from the list (OfficialEventsBrowserView.swift:134; OfficialEventComponents.swift:213-221); other hosts keep it |
| Subtitle line (wxml:59) | card subtitle (OfficialEventComponents.swift:214) | SAME |
| Gap 信息不全 + reason, warning colour (wxml:60-63, wxss .oe-gap) | label + reason, default colour (…:222-232) | FIX fixed: `.foregroundStyle(CYColor.warningText)` (…:230) |
| Gap reason fallback 关键承接方缺失，待补位 (utils/merchant-official-channel.js:66) | 来源未提供原因 | FIX fixed: `official.informationReasonUnknown` zh/en to MP copy (tools/g8_pages_strings/activity.json; tests test_official_event_information_warning.py:53, OfficialEventFlowTests.swift:150-151,163 updated) |
| Meta: 距开始/距结束 N 天/小时/分 · city · N 人参与 / —参与 (wxml:64-68, js:26-39) | countdown, city metadata row, `official.card.participants` / `participantsUnknown` (…:234-246) | NATIVE-EQUIVALENT: same facts and order as stacked metadata rows (QuestifyImageEntityMetadata) instead of one dot-joined line |
| Time text in warning colour, weight 600 (wxss .oe-time) | plain | FIX fixed: `.foregroundStyle(CYColor.warningText).fontWeight(.semibold)` (…:236-239) |
| Time fallback for non-countdown states repeats the status text (已结束 / 结算中) (js:31-32) | badge only | NATIVE-EQUIVALENT: the same text already sits in the status badge on the same card; not repeated |
| Under an hour: rounded N 分 (js:38) | live mm:ss `CYCountdown` (OfficialEventComponents.swift:285-296) | NATIVE-EQUIVALENT: live timer for the last hour |
| Collective bar + 全城已点亮 N% / `--` when missing (wxml:69-72) | ProgressView + `official.card.collective` / `collectiveUnknown` (…:247-252) | FIX fixed: `official.card.collectiveUnknown` zh 全城已点亮 --% (was —) |
| Card tap → official-detail (js:352-355) | NavigationLink → OfficialEventDetailView (…:134) | SAME |
| Entry motion pm20 stagger (wxss) | system list insertion | NATIVE-EQUIVALENT: system list animation, respects Reduce Motion |
| Share: 城瘾 · 官方活动 to the list (js:365-367) | no share on the list | FIX blocked: needs a new public universal-link route for the list page (PublicContentShareLink has event/route links only); share lane |
| Offline example marker (none on MP) | `OfficialReadOnlyNotice` only for offline fixtures (…:141) | NATIVE-EQUIVALENT: fixture-only, absent in production |

## 活动详情 (pages/activity/detail/index → subpackageMember/components/cy/scene-play-activity-detail → App/ActivityDetailView.swift + sections)

Look/theme: no route look. MP shell `isMerchantViewer ? 'theme-merchant' : 'theme-dark'` (detail/index.wxml:2, index.js:28-37). App was always `.player`. FIX fixed: `.cyPushedChrome(domain: session.account?.userType == 2 ? .merchant : .player)` (ActivityDetailView.swift:69-70) and `viewerDomain` on the list (…:139-140, 575). Sheets stay `.player` (pinned by test_global_chrome_domain_contract.py:283-288).

| MP | App | verdict |
|---|---|---|
| cy-nav-bar plain + cy-page-title 活动详情 (detail/index.wxml:6-7) | inline title, empty over the hero, name once scrolled (ActivityDetailView.swift:167-173, 249-250) | NATIVE-EQUIVALENT: inline nav title that picks up the name on scroll replaces the big in-page title |
| Loading cy-skeleton detail (scene wxml:2) | `CYSkeleton(variant: .detail)` (…:396) | SAME |
| Error 活动详情无法打开 + sub msg + 重新读取 (wxml:3, js:238,330-331) | `activity.detail.openFailed` + `parityB.alt.reload` 重新读取 (…:221-231) | FIX blocked: sub (server msg / 网络异常，请重试。) not carried by `ActivityDetailFailure` (Core) |
| 401 → (state 'login' declared, not rendered) | sign-in state 登录已过期 + 登录 + 重新读取 (…:205-219) | NATIVE-EQUIVALENT: app session sign-in sheet; MP routes 401 through its global relogin |
| Whole-page cancelled 活动已取消 / 退款进度见订单 / 查看我的订单 or 返回活动列表 (wxml:5-6, js:436-441) | `ActivityCancelledStateView` same copy + CTA rule (…:243-248; MPGap/PlayerContent/PlayerContentRound2Views.swift:189-215) | SAME |
| missing id → kind missing-param + 返回 (wxml:7) | route-level `unavailable` (MPReviewedPageScreen.swift:130) | NATIVE-EQUIVALENT: invalid id never reaches the page |
| empty 活动不存在 + 返回活动列表 (wxml:8) | `activity.detail.missing` + 返回活动列表 (…:196-204) | SAME |
| Club gate: title = server message or 来自俱乐部的活动，加入后查看, no sub (wxml:10, js:256) | title 需要俱乐部成员身份 + message/hint as a second line | FIX fixed: title is the message, else `activity.clubRequired` → 来自俱乐部的活动，加入后查看; no second line (…:400-414); UI test ActivityFlowTests.swift:57 updated |
| Gate CTA 去加入俱乐部 (clubId) / 返回活动列表 (no clubId) (wxml:10, js:672-679) | 去加入俱乐部, else a 暂时无法打开对应俱乐部 line | FIX fixed: no clubId → 返回活动列表 button (dismiss) (…:436-441) |
| Hero: cover or plain fallback, shade, status badge, title, 活动时间 · start - end (wxml:13-21) | `E1ActivityHero` cover / `bgSurfaceSubtle`, gradient, chip, title, `activity.hero.when` (E1ActivityDetailParts.swift:46-140) | SAME |
| Hero status = backend `stateText` (draft/pending/rejected/offline/notStarted/running/completed) || 状态待确认 (js:97-100, 299) | chip from dates only (即将开始/进行中/已结束) (E1ActivityDetailParts.swift:70-84) | FIX blocked: `ActivitySummary` (Core) does not decode `state`/`stateText`; a Core contract change for the activity-model lane |
| No start date → 时间待定 (js:306-308) | line hidden | FIX fixed: `activity.hero.whenTbd` 时间待定 (E1ActivityDetailParts.swift:~120-126) |
| (none) | live starts-in line + 添加到日历 (E1ActivityDetailParts.swift:~110-130) | NATIVE-EQUIVALENT: iOS EventKit add-to-calendar on the date; derived from the same dates |
| Cancelled notice 该活动已被主办方取消 / 原因：… / 退款进度见对应订单详情 (wxml:24-28) | same three lines (ActivityDetailView.swift:458-471) | SAME |
| Meta 分类 (or —) (wxml:34) | row hidden when no category (…:915-921) | FIX blocked: owner P0 rule "no placeholder as data" (ActivityDetailView.swift:909 comment) |
| 集合点 tappable → openLocation, label addressName/address/查看地图 (wxml:35) | Button → Maps, `.named` / 查看地图 (…:922-933, 963-970) | SAME |
| 集合点 without coords: value or — (wxml:36) | 位置待确认 | FIX blocked: owner P0 rule (no dash as data) |
| (none) | static map snippet under 集合点 (…:933-936) | NATIVE-EQUIVALENT: MapKit preview of the same openLocation target (owner rule level B) |
| 已报名 N 人, unread → 0 (wxml:37, js:30-34) | `activityParity.header.registeredCount` with `?? 0` (…:937-943) | SAME |
| 主题路线 › 查看路线 → topic (wxml:38) | NavigationLink 主题路线 / 查看路线 (…:944-952) | SAME |
| 关于这场活动 (wxml:41-44) | Section("activity.about") (…:486-492) | SAME |
| Host: 主办方 (shop) / 主理人 + avatar + 商家 / 发起人 · 主理人 (wxml:46-52) | ActivityPeopleSection organizerShop / host rows (ActivityPeopleSection.swift:20-38) | SAME |
| Registrants: `{{count||0}} 人已报名` + avatar wrap (wxml:54-61) | grid of avatars; title fell back to 报名玩家预览 when count unknown | FIX fixed: title always `activity.pinned.going \(count ?? 0)` (ActivityPeopleSection.swift:82-85) |
| 关联玩法模板 rows: image/placeholder, title, `N人 · M 分钟` meta, arrow (wxml:63-76, js:265-276) | title + two LabeledContent rows 人数 — / 时长（分钟） — | FIX fixed: single meta line, missing parts omitted (ActivityAssociatedPlaysSection.swift:28-52; keys activityAssociated.meta.*) |
| Template image (`imgUrl`) (wxml:70-71) | not shown | FIX blocked: Core `ActivityAssociatedPlay` deliberately drops `imgUrl` (Core/ActivityDetail.swift:78-79); Core model lane |
| 票种 heading, empty 暂无票种 (wxml:79, 102) | header 票种, `activity.source.noTickets` 暂无票种 (ActivityDetailView.swift:500-510) | SAME |
| Ticket head name + price; unknown price 价格待定 (js:61-62) | name + price; unknown read 价格待确认 | FIX fixed: `activity.ticket.priceTbd` zh 价格待定 (en unchanged, UI test ActivityFlowTests.swift:24 still holds) (ActivityPresentationComponents.swift:189-192) |
| Meta 场次时间 … / 场次时间待定 (js:59, wxml:85) | `TopicXcxFacts.sessionTime` / `activity.ticket.sessionTbd` (ActivityPresentationComponents.swift:157-163) | SAME |
| Inventory 剩余 N 张 / 已售罄 (js:63) | 剩余 N / 已售罄 | FIX fixed: `activity.ticket.left %lld` zh 剩余 %lld 张 |
| Inventory unknown — (js:63) | 余票待确认 | FIX blocked: owner P0 (no dash as data) and pinned by UI test ActivityFlowTests.swift:25 (`activity.ticket.inventoryUnknown`) |
| Window text (已开始/已结束…) (js:69, ticket-window.js) | `TicketWindowRule` label (ActivityPresentationComponents.swift:173-178) | SAME |
| 查看阵容与截止时间 / 收起阵容 toggle, open when only one selectable (wxml:86, js:290) | DisclosureGroup same copy, `startsExpanded` = onlySelectableTicketID (ActivityTicketRegistrantRows.swift:6-27; ActivityDetailView.swift:507) | NATIVE-EQUIVALENT: DisclosureGroup is the iOS expand control |
| Expanded: description, 报名截止 {endTime}, registrants avatar+name, empty 这个票种还没有人报名 (wxml:87-97) | description, `activity.ticket.deadline` (signupDeadline), meeting point, registrant rows / empty (ActivityTicketRegistrantRows.swift:29-94) | NATIVE-EQUIVALENT: same lines; deadline uses the server signupDeadline field the MP derives from endTime |
| Ticket tap selects it; disabled 立即报名 tap marks tickets red + scrolls (js:364-394) | ticket chosen inside the registration sheet (RegistrationSheetView.swift:240-264) | NATIVE-EQUIVALENT: the sheet owns the picker (sheet = MP baoming); no half-selected page state |
| Review head: average (or —) + N 条评价 + 写评价 (wxml:106-108) | LabeledContent 平均评分 X / 5, 评价总数 N, 写评价 row (ActivityReviewsSection.swift:20-45) | NATIVE-EQUIVALENT: system Form label/value rows; known-zero vs unknown semantics pinned by test_activity_reviews.py and ActivityFlowTests.swift:159-197 |
| 写评价 always shown (wxml:108) | only after the start date | FIX fixed: `canReview` → true (ActivityDetailView.swift:715-717) |
| Comment: name || 城瘾玩家, time, stars ×rating, text; empty 还没有评价 (wxml:110-117) | ActivityReviewCard same; empty `activity.reviews.empty` (ActivityReviewsSection.swift:47-140) | SAME |
| (none on page) | footer 评论积分须符合参与及首评条件… (ActivityDetailView.swift:520-528) | FIX blocked: UI test anchor `activity.detail.readOnly` (ActivityFlowTests.swift:38) and test_activity_design_structure.py:89 pin it |
| Review form inline: 评价场次, 关闭, hint 未参与本次活动的评价不计首评积分, 5 stars, 300 chars 写下你的真实体验, ≤9 images 添加图片, 评价没有发布 + 重试, 发布评价 (wxml:133-145) | ContextualReviewComposer sheet: same title/hint/placeholder/limit/photos/failure/publish copy (ContextualReviewComposer.swift:54-185) | NATIVE-EQUIVALENT: sheet with nav title + cancel replaces inline form + 关闭 |
| Host cancel form (取消活动, hint, 100-char reason, 暂不能取消这场活动 / 重新检查, 确认取消并退款) (wxml:121-131) | ActivityHostCancelSheet / Section (ActivityHostCancelView.swift:80-340) | NATIVE-EQUIVALENT: sheet; refund write gated (TEST-only), Release shows 取消活动并退款 disabled + 退款功能暂未开放 (ActivityDetailView.swift:806-822) |
| Footer share button (wxml:148) | toolbar share (…:268-275) | NATIVE-EQUIVALENT: share in the nav bar, share card sheet |
| (none) | 举报 menu (UGCSafetyMenuButton) (…:256-266) | NATIVE-EQUIVALENT: App Store UGC report requirement |
| Footer main: 活动已取消 (disabled) / owner 取消活动并退款 / `noTicketText || 立即报名` / 查看报名 · 继续探索 · 查看足迹 / — (wxml:149-153, js:78-88, 325) | CYFooterBar with the same states and keys activity.cta.* (…:777-855; Core/ActivityDetail.swift:178-200) | SAME |
| `—` disabled button (actionFor unavailable) (wxml:153) | footer hidden (…:776-783) | NATIVE-EQUIVALENT: owner rule 2 "no dead controls" (comment …:774-776) |
| Merchant tap → toast 商家用户不可报名活动; own → 不可报名您发布的活动; 已报名 → 您已报名该活动 (js:400-412) | merchant toast `activity.signUp.merchantBlocked` (…:833); own/registered never show 立即报名 | NATIVE-EQUIVALENT: the footer already swaps to host-cancel / registered states, so those toasts are unreachable |
| Guest 立即报名 → login first (js:399) | `guestSignIn` sheet then sheet opens (…:48-66) | SAME |
| (none) | 游戏内频道 row + 更多信息 disclosure (play session, character card, play runtime) (…:530-561, 663-698) | NATIVE-EQUIVALENT: app-only native play entries, collapsed behind one row after all MP sections |
| Pull-to-refresh: reload on onShow after navigation (js:166-175) | `.refreshable` + reload on sheet dismiss (…:331, 569) | NATIVE-EQUIVALENT |

## 报名 / 结算 (pages/activity/baoming/baoming → App/RegistrationSheetView.swift, ActivityTicketRegistrantRows.swift, AppSession+RegistrationAppPay.swift)

Look/theme: no route look; MP `theme-dark` (baoming.wxml:8). App `.themeDomain(.player)` + `.cyDomainPageBackground()` (RegistrationSheetView.swift:199-200). SAME. Payment stays gated (`paymentsOpen`, …:39); not touched.

| MP | App | verdict |
|---|---|---|
| Page title 结算 in nav bar (baoming.wxml:12, json) | sheet title `registration.form.title` 结算 (…:201-205) | NATIVE-EQUIVALENT: a `.sheet` over the detail with grabber + ✕ replaces the pushed page |
| Route `baoming?activityId&ticketId` | detail with `opensRegistrationOnLoad` + `registrationTicketID` (MPReviewedPageScreen.swift:131-136) | NATIVE-EQUIVALENT |
| missing-param → 返回 (wxml:19-20) | route `unavailable` | NATIVE-EQUIVALENT |
| Loading skeleton + disabled footer placeholder (wxml:61-64) | the detail's skeleton; sheet opens on a loaded detail | NATIVE-EQUIVALENT |
| Gate 入会后可报名 / 去加入俱乐部 or 去发现活动 (wxml:67-69) | detail club gate (see 活动详情) | NATIVE-EQUIVALENT: the sheet only opens on an allowed detail |
| Error 活动信息加载失败 + 重试 (wxml:74) | detail error state 活动详情无法打开 + 重新读取 | NATIVE-EQUIVALENT: same terminal read failure handled before the sheet |
| 你已报名这场活动 · 查看我的报名 (wxml:25-30) | `registrationParity.alreadyRegistered` + 查看我的报名 (…:396-408) | SAME |
| 参与人信息* row → popup (wxml:32-35) | section header 参与人信息 + picker row → `.sheet` (…:796-833) | NATIVE-EQUIVALENT: row title 已保存的参与人 inside the 参与人信息 section; required mark is the disabled submit + footnote |
| Selected participant name + phone (wxml:46-54) | value name, detail masked phone 139****0000 (…:813-815, 855-861) | NATIVE-EQUIVALENT: ADA 11-28 #5 masking on a shared screen |
| Participant loading / 参与人信息加载失败 + 重试 / 参与人信息暂未更新 + 重试 (wxml:37-43) | CYLoadingStateView / CYEmptyState / CYInlineError same copy (…:799-823) | SAME |
| Participant field errors 参与人信息需要包含姓名/手机号/格式不正确 (js:1699-1716) | inline name/phone fields + `registration.form.phoneHint` (…:835-848; Core/RegistrationUIForm.swift) | NATIVE-EQUIVALENT: inline validation instead of re-opening the popup |
| Popup 选择参与人信息: rows radio, empty 还没有参与人信息 + 新增参与人信息, footer 管理参与人信息 (wxml:284-310) | `.sheet` list, ContentUnavailableView + 新增参与人信息, bar 管理参与人信息 (…:268-345) | SAME |
| Selecting closes silently (js:573-585) | closed + toast 已选择参与人 | FIX fixed: toast removed (…:288-290) |
| 活动信息 card: poster or cover-route fallback, name or —, time, 集合点 · {meetingPoint}, venue tap → map (wxml:77-105) | activitySection same order (…:412-470) | SAME |
| Name missing → — ; venue missing → — (wxml:94,100) | 活动信息待同步 / 位置待确认 | FIX blocked: owner P0 "no placeholder as data" |
| 暂无可用票 (wxml:107-108) | `noTicketsBlock` 暂无可用票 (…:591-597) | SAME |
| 报名已截止 (not sold out, not registered) (wxml:113-114) | ContentUnavailableView 报名已截止 + extra line 本场报名已截止，请选择其他票种或场次。 (…:897-907) | FIX blocked: the extra line carries the UI-test anchor `registration.form.signupClosed` (RegistrationWaitlistUITests.swift:24) |
| 优惠 block (offers/promotions/tiers/完局奖励) (wxml:121-141) | `G6PromotionCatalogSection` (…:172-175) | SAME |
| 费用明细: ticket row (› + 选择票种 sheet when >1 and not OFFERED) (wxml:143-155, 355-357) | `ticketSection` + ticket `.sheet` (…:930-955, 240-264) | SAME |
| (no inventory line in 费用明细) | 剩余名额未知 when inventory unknown | FIX fixed: line removed (…:962-963) |
| 儿童年龄 picker 请选择 / N 岁 (wxml:157-162) | `Picker("registration.childAge.title")` (…:975-985) | NATIVE-EQUIVALENT: menu Picker replaces cy-dropdown |
| 订单金额 only with a deduction below (wxml:164-167) | `registrationParity.orderAmount` same rule (…:1131-1140) | SAME |
| 俱乐部会员权益 -¥ / 优先报名已生效 / 部分名额优先留给会员 (wxml:168-174) | `registrationParity.clubBenefit` (…:1145-1150) | SAME |
| 原价 strike + server adjustments (wxml:177-184) | `registration.marketing.listAmount` + adjustments (…:1152-1166) | SAME |
| 通行证 · 你已可直接游玩 (wxml:185-188) | `registration.pass.*` (…:1167-1170) | SAME |
| 积分抵扣（抵扣积分N） -¥ + toggle; hidden for ¥0 / no points (wxml:191-199) | points rows (…:1172-1192) | SAME |
| 总计 (wxml:200-203) | `registration.form.total` (…:1193-1196) | SAME |
| 包含内容 delivery rows (wxml:207-213) | `deliverySection` (…:879-883) | SAME |
| 退款规则 三档 集合前/开始前 24 小时以上 全额退 / 24 小时内 退 50% / 开始后 不退 (wxml:217-223, utils/refund-tiers.js) | `refundTiersSection` MpFresh table, same copy (…:1227-1245) | SAME (table `MpFresh.xcstrings`, unchanged) |
| 主持预约: 状态 / 付款截止 / 撤销申请 / 请求主持 (wxml:226-242) | `hostReservationSection` (…:993-1020) | SAME |
| 候补状态 card states (读取中 / 名额已为你保留 / 候补排队中 / 已生成待支付报名单 / 报名已确认 / 读取失败 / eligibility copy / 加入·重新加入候补) (wxml:245-281, js:150-180) | `waitlistSection` keys registration.waitlist.* (…:1022-1104) | SAME (verified in docs/parity-g2) |
| 退出候补 modal (wxml:251/258 → js) | confirmationDialog 退出候补队列? (…:506-517) | NATIVE-EQUIVALENT: action sheet confirmation |
| Submit error 这次报名还没完成 / 暂不可报名 + 重新提交 (wxml:318-320) | RegistrationOperationSections / footnote (…:150-152, 738-746) | SAME |
| 商家暂停营业，暂不可报名 (wxml:322) | `topicXcx.merchantClosed` (…:884-893) | SAME |
| Separate unticked consent 同意将姓名、手机号提供给主办方，用于报名核验 (wxml:326-330) | Toggle `registration.r3.hostShareConsent` (…:732-736) | NATIVE-EQUIVALENT: Toggle is the iOS checkbox; unticked by default |
| Button label = reason chain (请选择参与人信息 / 请先勾选信息共享同意 / 报名已截止 / 确认价格并付款 / 付款 / 确认报名 / 检查支付服务…) (wxml:331) | button names the action; the reason is a footnote above it (…:621-640, 738-790) | NATIVE-EQUIVALENT: owner sweep 04:50 "a block never becomes the button label"; same reason strings |
| Unchecked consent tap → tips 请同意向主办方提供报名信息 (js:1693-1695) | disabled button + footnote 请先勾选信息共享同意 + toast on tap (…:752-760) | NATIVE-EQUIVALENT |
| (no pre-create confirm) | alert 确认报名？ with summary (…:531-548) | FIX blocked: confirmation is the write-safety contract of `RegistrationUIFlow.prepareConfirmation` (registration lane) |
| 本单不可退 modal (js:1728-1745) | `NonRefundable24hNotice` alert, same copy (…:496-501; Core/RegistrationCheckoutPresentation.swift:618-623) | SAME (only reachable with payments open) |
| 取消只退 50% modal (js:1746-1762) | absent | FIX blocked: payment-gated (only for paid orders with `paymentsOpen`) and needs Core quote `refundPercentNow`; pay lane |
| Result sheet 报名成功 / 确认支付结果 / 支付成功 / 这笔没有付成功 / 支付结果待确认 (js:1927-2025) | result section + `PlayPaymentPendingModal` (…:363-394, 577-588) | SAME (pay states gated) |

## 官方活动详情 (pages/activity/official-detail/index → App/OfficialEventDetailView.swift)

Look/theme: no route look; MP `isMerchantViewer ? 'theme-merchant' : 'theme-dark'` (official-detail/index.wxml:1). App was always `.player`. FIX fixed: `viewerDomain` param (OfficialEventDetailView.swift:41-42, 299, 323) passed from the route (MPReviewedPageScreen.swift:145-150).

| MP | App | verdict |
|---|---|---|
| Command recovery card 查询原请求 / 按原输入重试 / 终止… / 确认结果 (wxml:2-14) | `signupRecovery()` first row (OfficialEventDetailView.swift:160) | SAME (g2) |
| Refresh line 正在更新活动详情… (wxml:22) | `mpr3.official.detail.refreshing` (…:137) | SAME |
| Hero: cover only + category + 城瘾官方 发起 logo (wxml:24-36) | OfficialEventCard (cover + title + status + meta) then category + logo + 城瘾官方 发起 (…:166-172) | FIX blocked: replacing the full card with a cover-only hero needs a new hero component; the card duplicates title/meta that the MP shows in facts/overview |
| Facts strip 参与 / 我的进度 / 活动周期 / 开放时间 / 活动范围 (+countdown/status) / 活动任务 (wxml:38-71) | `OfficialDetailFactsStrip` same labels (official.detailParity.fact.*) (…:173-176) | SAME |
| Overview: title, subtitle||story, city + map pin (wxml:73-87) | Section title / intro / city Label (…:177-187) | SAME |
| cy-event-attendance (V2 only) (wxml:91) | `OfficialAttendanceSectionView` when V2 and signed in (…:189-195) | SAME |
| 活动介绍 horizontal cards with 已验证 (wxml:93-109) | Section rows title + description (…:196-207) | NATIVE-EQUIVALENT: list rows replace the horizontal card scroller |
| 详情信息 story (wxml:111-114) | Section `official.detailParity.storyHeading` (…:208-212) | SAME |
| 我的活动任务 + eligibility chip, 报名后的到达才计入活动, 活动暂时暂停：… / 等待运营处理后恢复, 绑定主题名称没读到, rows 已验证/去验证/自动同步/暂不支持, empty 暂无任务 (wxml:116-141) | V2 Section same copy (…:213-252) | SAME |
| 赛事榜单 / 暂无成绩 (wxml:143-153) | `OfficialEventLeaderboardRead` (…:254-256) | SAME |
| 活动奖励 only when configured (wxml:156-164) | `rewardsAndCollective` (…:87-106) | SAME |
| 全城已点亮 pct / current / threshold, tip 开启且集体达标… / 未配置集体奖励 (wxml:166-178) | collective Section, `collectiveTipKey` (…:107-121; Core/OfficialEventDetailPresentation.swift:218-220) | SAME |
| 安全须知: consent 我已阅读并同意《title》 + 按平台规则，你暂时不能报名这一场。 (wxml:180-184) | `safetyNotice` title text; consent lives in `OfficialParticipationActions` (…:74-85) | NATIVE-EQUIVALENT: the policy consent sits with the sign-up action it gates |
| 主办控制台 entry (wxml:191-195) | `OfficialOrganizerEntryRow` (…:262) | SAME |
| (none) | 参与情况 section (state / progress / eligibility / 登录) (…:263-287) | NATIVE-EQUIVALENT: the MP shows the same facts in the facts strip + CTA; the app adds an explicit signed-out 登录 |
| CTA bar share + cta text (wxml:199-207) | toolbar share + pinned `ctaBar` (…:300-316) | NATIVE-EQUIVALENT: share in nav bar |
| Load errors 链接已失效 / 活动内容不可用 (no sub) / 活动内容没加载成功 + msg / 网络没连上 + 活动详情加载失败，连接恢复后可以重试。 (js:267-325) | `issueCopy` titles + detail lines (…:57-71) | FIX blocked: 活动内容不可用 gets an extra detail line because `OfficialIssueCopy.detail` is non-optional (shared component) |

SUMMARY | 活动列表 | SAME=11 | NATIVE=12 | FIXED=8 | BLOCKED=3
SUMMARY | 活动详情 | SAME=17 | NATIVE=17 | FIXED=9 | BLOCKED=8
SUMMARY | 报名 / 结算 | SAME=20 | NATIVE=12 | FIXED=2 | BLOCKED=4
SUMMARY | 官方活动详情 | SAME=11 | NATIVE=4 | FIXED=1 | BLOCKED=2

## For other lanes
- Core activity model: decode `cms_activity.state` / `stateText` into `ActivitySummary` so the detail hero badge reads the backend lifecycle text (MP scene-play-activity-detail/index.js:97-100, 299) instead of date-derived 即将开始/进行中/已结束.
- Core activity model: keep `memberTemplateList[].imgUrl` for the 关联玩法模板 thumbnail (wxml:70-71).
- Core errors: carry the server message for list/detail load failures (MP cy-error `sub`).
- Pay lane: 取消只退 50% confirmation (baoming.js:1746-1762) once payments open.
- Share lane: public link + share for the official-event list (list/index.js:365-367).
- Owner P0 "no placeholder as data" vs MP `—` (分类 —, 集合点 —, 余票 —, 活动名称 —): needs an owner call to flip.
