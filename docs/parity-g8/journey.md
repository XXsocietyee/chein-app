# G8-journey: mini-program vs app, screen by screen

Branch `parity/g8-journey` (from `origin/parity/g1-integration`). MP truth: `XXsocietyee/chengyin` `feature/wave2-integrated-1130`
(`chengyinhub-xcx/`, 3ea519a6). Target (owner, 2026-12-01): not pixel-identical, but the same content, copy, order, rules, flows,
states, route looks and colours as the MP, built natively on iOS (`docs/parity-g6/ADA-BAR.md`).

Method: for every MP page in scope the .wxml/.wxss/.js and the components it uses were read element by element (copy verbatim,
states, looks), the SwiftUI counterpart was traced to file:line, and each row got a verdict: SAME, NATIVE-EQUIVALENT (native
control named), FIX (fixed, commit cited) or FIX-BLOCKED (reason). The work ran as five sub-lanes with disjoint app files; each
sub-lane's tables follow below as Parts T, J, R, S and C. New copy lives in per-part tables `Resources/ParityG8Journey{T,J,R,S,C}.xcstrings`
(scripts `tools/add_parity_g8_journey_*_localizations.py`, accessor `App/ParityG8JourneyText.swift`), tests in
`Tests/AppUnitTests/G8Journey{T,J,R,S,C}Tests.swift`.

No Swift toolchain was available: nothing was compiled or run on a simulator. `tools/generate_project.py` and
`tools/check_scaffold.py` were run on the combined branch (PASS, after typing the roam check-in haptic); each part lists the contract checks it ran (failures noted there
fail identically on the base).

## Summary

| part | screens (MP routes) | SAME | NATIVE-EQUIVALENT | FIX fixed | FIX blocked |
|---|---|---|---|---|---|
| T: template / topic detail, 出发前, topic preview | 4 | 71 | 27 | 9 | 7 |
| J: journey landing, seats, settle, report, promo; team detail / join | 7 | 86 | 28 | 29 | 10 |
| R: roam home `pages/roam/index` (12 sheet/state sections) | 1 (12 sections) | 74 | 42 | 12 | 11 |
| S: roam sub-pages (9) and tools pages (4) | 13 | 106 | 39 | 21 | 5 |
| C: growth, leaderboard, badges (enamel / 3D), stamps, object cards, pass reveal | 8 | 54 | 41 | 20 | 14 |
| **total** | **33** | **391** | **177** | **91** | **47** |

Fix found along the way: `App/TeamPageParityViews.swift` passed the `String?` from `TeamPagePresentation.memberCountText`
(changed in G5 3a03059c5) into `Text(verbatim:)`, which would not compile; fixed in fd8700ec5.

### FIX-BLOCKED, grouped by who can unblock
- **Owner decision (approved app-only additions or approved visuals):** T 路线总站点 row, 可参加的活动 section, 开放状态 section, 未解锁章节 row;
  J 等队友加入 tag, invite-card cover image and colour swatches, 反馈问题 row, rank-board 无有效报名 note, team role / chat entries;
  R passport extra tiles (徽章墙, 时光胶囊), first-entry atmosphere video; S session share card shared with the roam finish card;
  C 新徽章已点亮 visible row, 收集册 opening motion, 3D badge 链接已失效 state.
- **Play / NativeR2 / PLAYPOI lanes:** R location-denied 去设置 copy (NativeR2 MapHome); C stamp camera copy, save error and auto-open
  (`NativeStampCaptureView`), stamp album layout/tabs/count/retry copy (`NativeStampAlbumView`); C 藏品 rename failure copy
  (`PlayerGapViews`); J cancel-modal full-width ？ (`PlayAreaPopupSurfaces`); S node photo step (`ChallengePOIHostView`).
- **Core contract / backend:** T 已参加 N 人 (`playerCount` not decoded); J rating `topicId`/`activityId` meta; R guest nearby read
  (backend), shop stamp progress, merchant place labels (`merchantId`), settle report errors, stamp captions, partial settle result;
  S node reviews write path.
- **Shared catalog keys pinned by tests:** T empty-reviews copy (`topic.reviews.empty`); J 正在提交 (shared `CYResultButton` key);
  S nearby count line under 地点/商家 filters; C badge-code scroll (layout check forbids `.onAppear`).
- **Capability gates (not flipped):** T 用这个模板 (topic-template copy write), J gift claims (`journeyGiftClaimsEnabled`),
  S citystamp exchange failure reasons (`stampExchange`), R 足迹边缘 hint (`roamNpcEvent`).


# Sub-lane T: topic (route) detail, template detail, topic preview, topic-template detail

MP truth: `chengyinhub-xcx` (`feature/wave2-integrated-1130`). App: `parity/g8-journey`. I read the earlier parity work first (`docs/parity-g1/template.md` covers the three templatedetail pages; the topic page has many earlier `mp-home r3`, `R7-PC-B1-*` and `C13` passes). The rows below re-check every element against the current MP. New copy is in `Resources/ParityG8JourneyT.xcstrings` (`tools/add_parity_g8_journey_t_localizations.py`). The tests are in `Tests/AppUnitTests/G8JourneyTTests.swift`.

Fix commits:
- `8da365756`: the stat bar follows `buildTopicStatBar` (free-explore cells, all cells in a horizontal scroll, no invented 站数 cell, 家 unit). 出发前 shows 「N 个章节」 only when `totalChapterCount` is set.
- `fe6c9533e`: the paywall title is 解锁完整体验 and the extra 部分章节参与后解锁 line is gone. The 场次 note always shows and the invented 暂无场次 is gone. The topic-preview failure title is 主题模板加载失败.
- `21c761ee1`: the topic-template detail head has no subtitle and falls back to 主题模板. 总时长 uses the MP `fmtSec` text (「N 小时M 分」). The stop card has no extra interaction-type line.
- `633318330`: the Beta block shows only the Beta 试玩 badge and the owner's 转为正式主题 button. The MP removed its feedback-note line.

The topic page is themed `theme-dark` on the MP. The app uses the system player domain (`cyPushedChrome(domain: .player)`, insetGrouped list) with the approved DesignSystem tokens. The topic page has no route look (STARDUST/PAPER/SURVIVAL/CYBER); route looks apply only inside play.

## Topic (route) detail (pages/topic/index/index)

App counterparts:
- Page and states: `App/TopicDetailView.swift`.
- Hero, tabs, stat bar, lineup, bar, 出发前 and route: `App/TopicXcxSections.swift`.
- Stat row and badge: `App/TopicXcxThemeBadge.swift`.
- Reviews: `App/TopicReviewsContent.swift`.
- 节点介绍: `App/TopicChapterCardsSection.swift`.
- 组队: `App/TopicTeamsCard.swift`.
- Rules: `Core/TopicDepartNotes.swift` and `Core/TopicXcxFacts.swift`.

The MP switches between three tab panes (详情 / 故事 / 路线). The app keeps all three in one scrolling list, and a segmented control scrolls to each anchor and pins under the bar. That design was already approved (native r2), so tab-pane membership is not a FIX.

| MP | App | verdict |
|---|---|---|
| Loading: `cy-skeleton type="detail"` (index.wxml:39) | `CYSkeleton(variant: .detail, label: "topic.loading")` (TopicDetailView.swift:101) | SAME |
| Missing id: `cy-empty kind="missing-param"` + 返回 (wxml:31) | the router never pushes without an id; the reader's refusal shows `TopicDetailIssueState` (TopicDetailView.swift:108) | NATIVE-EQUIVALENT (a typed push cannot lack an id) |
| Signed out / 401: `cy-empty` with a sign-in title (wxml:33) | `topic.unauthorized` 登录后查看主题… + 登录 + 重试 (TopicDetailView.swift:~1013) | SAME |
| Refused (审核中/下架): 主题暂时无法打开 + 返回 (index.js:2567) | `mpfresh.topic.refused.title` 主题暂时无法打开，它可能在审核中、未通过或已下架。 + 返回, plus 去票夹 when opened from a ticket (TopicDetailView.swift:~1030) | SAME |
| Load failure: `cy-error` 主题详情加载失败 + 重新加载 (index.js:2578, wxml:34) | 主题详情加载失败 title + `TopicIssueView` 重试 (TopicDetailView.swift:~1050) | NATIVE-EQUIVALENT (system ContentUnavailableView; 重试 is the app-wide retry word) |
| Top bar: back, docked story mini-cards, the topic name after the hero scrolls (wxml:15-23) | system back; `navigationTitle` shows the name once the hero has scrolled away (TopicDetailView.swift:113) | NATIVE-EQUIVALENT (inline nav title replaces the custom bar; the story-card stack is decorative) |
| Cover screen: Ken-Burns cross-fade photos, type 城市定向/自由探索, title, subtitle, 查看详情与报名 (wxml:43-68) | one hero: `NativeMediaGalleryEntry` photos (TopicDetailView.swift:351), then the type eyebrow, the title and the 20-character intro | NATIVE-EQUIVALENT (approved PL-23 single hero; the tabs and the bottom bar carry 查看详情与报名) |
| No cover: `cover-brief` type / name / subtitle or storyText (wxml:56-60) | `cover-route` mark, type, title, intro or 往下滑动看玩法、场次和报名 (TopicDetailView.swift:328-342) | SAME |
| Detail hero: publisher avatar + name + 发布 (wxml:89-92) | `TopicXcxHero`: avatar, name, 发布 (TopicXcxSections.swift `TopicXcxHero`) | SAME |
| Hero intro `heroIntro` (wxml:94) | `TopicXcxFacts.heroIntro` line under the title | SAME |
| Hero CTA: 去票夹 / 招募中 · 未开售 / 定价中 · 未开售 / 立项待审 · 未开售 / 已截止 / 立即报名 / `¥X 随时开玩` (topic-motion.js `buildHeroCta`; wxml:96) | `TopicXcxActionBar` with the same `topicXcx.cta.*` copy (TopicDetailView.swift:700) | NATIVE-EQUIVALENT (a sticky safe-area bar replaces the hero button and the docked corner button `dock-cta`, wxml:546) |
| 收藏 / 取消收藏 and 分享主题 squares (wxml:97-99), docked 收藏 (wxml:547) | `TopicXcxToolbarActions` share + 收藏 in the toolbar (TopicDetailView.swift:120) | NATIVE-EQUIVALENT (toolbar items and ShareLink; the share card `cy-share-card`, wxml:575, is the system share sheet with a poster) |
| Owner review chip `ownerStateText` (wxml:101) | `topic.ownerReviewState` label (TopicXcxHero) | SAME |
| 商家暂停营业，暂不可报名 (wxml:103) | said once, in the bottom bar (`topic.availability.merchantClosed`) | NATIVE-EQUIVALENT (one place, the bar) |
| Owner 移交给俱乐部承接 (wxml:107) → 选择承接俱乐部 sheet (wxml:549) | bordered button (TopicDetailView.swift:389), club-picker sheet, confirm alert, 已移交 alert | SAME |
| Beta block: Beta 试玩 badge + owner 转为正式主题 (wxml:114-120) | badge + owner button; the extra 「Beta 期主题，欢迎在评论区反馈体验」 note was removed | FIX → fixed in 633318330 |
| AIGC label (`utils/aigc-label.js`) | `AIGCLabel()` for `publishMode == ai_simple` (TopicDetailView.swift:385) | SAME |
| Stat bar: theme badge, then the cells from `buildTopicStatBar` (wxml:128-145; topic-detail-facts.js:47-101). City cells: 评价 (stars) / 预计游玩 N+ 小时 / 开放时间 / 总里程 公里 / 参与商家 家 / 已参加 人. Free-explore cells: 评价 / 有效期 N 天 / 参与商家 家 / 路线 不限 任意顺序 / 已参加. scroll-x, nothing dropped | before: city cells only, an invented 站数 cell, at most 3 cells beside the badge, no free-explore cells. Now (`TopicXcxStatBar`, `TopicXcxStatRow`, `TopicXcxStatRules.freeExploreValidDays`): all city cells, free-explore 有效期 / 参与商家 / 路线 不限 任意顺序 in a horizontal scroll, a 2-column grid at AX sizes | FIX → fixed in 8da365756 |
| Stat cell 已参加 N 人 (`playerCount`) | not shown | FIX-BLOCKED (Core contract: `TopicDetail` does not decode `playerCount`; adding a field is a shared Core contract change) |
| Tabs 详情 / 故事 / 路线 (free explore: 地点) (index.js:160,417; wxml:148-153) | `TopicXcxTabs` segmented Picker with the same labels, pinned under the bar (TopicXcxSections.swift:27) | NATIVE-EQUIVALENT (segmented control) |
| 详情: name heading + full subtitle (wxml:161-166) | subtitle in `.headline` (TopicDetailView.swift:448); the name is already the hero title | NATIVE-EQUIVALENT (the name is not repeated twice in a row) |
| — (MP has no total-stops row in 详情) | `TopicTotalStops` 路线总站点 row (TopicDetailView.swift:446) | FIX-BLOCKED (pinned by `TopicFlowTests.testPagedRouteDetailChapterAndBack` and `test_public_template_totals`; an earlier coordinator decision) |
| Audio guide row (`topic-audio`) | `PlatformAudioHost` (TopicDetailView.swift:449) | SAME |
| Free explore: 参与商家 · N 家 + merchant cards (wxml:170-173) | 参与商家 · N 家 row (TopicDetailView.swift:452-458); the cards are in the route section (`TopicRouteMapAndTeamsSection`) | NATIVE-EQUIVALENT (one card rail, in 地点) |
| 开局前准备 row → sheet: 可玩时段 (· 当前未开放), checklist, 开始游玩, 按平台规则，现在不能开始这个主题。 (wxml:175, 456-463) | `PlayTopicPrepSection` for joined viewers (TopicDetailView.swift:466; file `App/PlayRuntimeGapViews.swift`) | SAME (the content belongs to the Play lane; not edited) |
| 节点介绍: one card per chapter (image, name, meta, opens in place; endings left out) (wxml:178-200, chapter-cards.js) | `TopicChapterCardsSection` horizontal cards, one open at a time, Reduce Motion instant (TopicChapterCardsSection.swift) | SAME |
| 活动内容: story only, from `splitDescription` (wxml:210-215; depart-notes.js:27-56) | `TopicDepartNotes.split(...).story` under 活动内容 (TopicDetailView.swift:472-480) | SAME |
| 出发前 title + one line per note (wxml:217-220) | `TopicDepartSection` titled 出发前 (TopicXcxSections.swift `TopicDepartSection`) | SAME |
| 出发前 price lines: `自玩门票 ¥29`, `双人票 ¥49 起 · 2 人同玩一张票`; tickets count only with sessions; same-name tickets fold into the lowest 起 price (depart-notes.js:67-70; topic-motion.js:328-353) | `.price` rows: name left, price right, 「N 人同玩一张票」 as a caption (`TopicDepartNotes.items`) | NATIVE-EQUIVALENT (a label/value list row instead of one run-on line; same facts and words) |
| 出发前 「含 N 个章节、N 个节点、N 个玩法、语音导览 N 分钟」 (depart-notes.js:71-72; topic-detail-facts.js:104-121) | `.includes` row. Before: with no `totalChapterCount` the app counted the visible chapters. Now the chapter part needs `totalChapterCount > 0` (Core/TopicDepartNotes.swift) | FIX → fixed in 8da365756 |
| 出发前 中途可暂停，下次接着玩 (city only) (depart-notes.js:74) | `.pauseResume` (`topic.depart.pauseResume`) | SAME |
| 出发前 通关得勋章「name / 主题名 · 通关 / 通关纪念」 (depart-notes.js:75) | `.badge` with the same fallback chain | SAME |
| 出发前 通关后可领一张优惠券 (depart-notes.js:76) | `.coupon` | SAME |
| 出发前 practical lines from the description (depart-notes.js:77) | `.note` verbatim | SAME |
| Free-explore 场次 heading, 本期可售 N 张 (wxml:225-226) | Section 场次 + `topic.source.perkCapacity` (TopicDetailView.swift:492-497) | SAME |
| Session row: name / time / 集合点 · … / 退改 · … / price / 余 N 席 or 余席 —; tap opens the picker (wxml:227-239) | same rows; tap opens `TopicSessionSelectionView` (TopicDetailView.swift:498-532) | SAME |
| 场次内自由顺序，不带队 always under the sessions (wxml:240); nothing for an empty list | before: 「暂无场次」 for an empty list, and the note only when there were tickets. Now the note always shows and there is no empty line | FIX → fixed in fe6c9533e |
| — (MP has no activity list on this page; 查看场次 row when `selfPlay && !joined && activityList`, wxml:347) | Section 可参加的活动 with links to each activity (TopicDetailView.swift:540-555); 查看场次 is in the bar | FIX-BLOCKED (app-only section pinned by `SignedInContentDetailFlowTests` `topic.activities.empty`; removing it needs an owner decision) |
| — (MP has no 开放状态 block) | Section 开放状态: status line, 自玩通行证金额, 随时开玩 button (TopicDetailView.swift:562-579) | FIX-BLOCKED (`contextSelfPlay.open` is pinned by `test_w2_07_topic_parity`; it is the app's self-play entry. Owner decision needed) |
| 我的游玩记录 (`cy-theme-records`, wxml:573) | 我的游玩记录 row → `TopicThemeRecordsView` (TopicDetailView.swift:486) | NATIVE-EQUIVALENT (a pushed page instead of a sheet component; same rows and states) |
| 参与品牌: club first, then distinct merchants; avatar, name, 俱乐部/商家; tap opens club or merchant home (wxml:251-262) | `TopicXcxLineup` list rows with NavigationLink (TopicXcxSections.swift `TopicXcxLineup`) | NATIVE-EQUIVALENT (list rows) |
| 组队: 已组 N 支队伍 / 还差 N 人, team rows, 查看本场全部队伍 (wxml:266-279) | `TopicTeamsCard` (`topic.teams.*` copy) (TopicDetailView.swift:561) | SAME |
| 评价 title; empty: the 还没有评价 card is the write entry (wxml:284-287) | Section 评价; empty: `ContentUnavailableView` 「这条路线还没有评价。」 as the button (TopicDetailView.swift:587-592) | FIX-BLOCKED (copy: MP 还没有评价; the key `topic.reviews.empty` and its UI label are pinned by `test_topic_reviews.py` and `TopicFlowTests`, and its value lives in `Localizable.xcstrings`, which this lane may not edit) |
| Rating summary: average, round(average) stars, 基于N条评论, 写评价 (wxml:289-296) | 平均评分 4.2 / 5 ★, 评价总数 基于N条评论, a 写评价 button (TopicReviewsContent.swift) | NATIVE-EQUIVALENT (LabeledContent rows) |
| Distribution 5★…1★ bars (wxml:297-303) | `ProgressView` bars with a VoiceOver label (TopicReviewsContent.swift:47-60) | SAME |
| Review row: nickname, 已实走通关, time, stars, 举报 (wxml:305-318) | `TopicReviewCard`: name, verified chip, date, stars; 举报 in the context/safety menu | NATIVE-EQUIVALENT (report through the UGC safety menu) |
| Dimensions, tags, spoiler veil 含剧透 · 点击展开, photos after reveal (wxml:320-336) | chips, `TopicReviewSpoilerVeil`, photos | SAME |
| 查看全部 N 条评价 / 收起部分评价 / 加载中… when there are more than 5 (wxml:339-341) | same copy and accessibility labels (TopicDetailView.swift:603-614) | SAME |
| Topic 举报 row under the reviews (wxml:344) → 选择举报原因 (wxml:551) | `UGCSafetyMenuButton` in the toolbar (TopicDetailView.swift:126) | NATIVE-EQUIVALENT (toolbar menu, App Store UGC rule) |
| 写评价 sheet: 评价路线, 评 N 星, 请输入您的评价内容..., 添加图片 (up to 9), 发布评价 (wxml:466-504) | `ContextualReviewComposer` with `context.review.topicTitle/topicContents/addPhotos/publish` | SAME |
| 故事: story fan + 「这一章 / 这一页」 (wxml:352) | none | NATIVE-EQUIVALENT (decorative motion; the same chapters are listed below, and Reduce Motion users lose nothing) |
| 故事 head: name + story meta, lead subtitle (wxml:353-354) | the hero title + intro already carry these | NATIVE-EQUIVALENT (not repeated) |
| 人物 cast row (wxml:356-366) | Section 人物 `TopicCastRow` (TopicDetailView.swift:619) | SAME |
| 章节 / 护照 heading, chapter cards (label, title, lock or chevron, excerpt, meta; locked → buy) (wxml:367-377) | Section 章节 / 护照; NavigationLink rows, a locked row opens the self-play sheet (TopicDetailView.swift:621-646) | NATIVE-EQUIVALENT (list rows push the chapter page instead of expanding in place) |
| 主要角色 (wxml:378-383) | `G6TopicCharactersSection` 主要角色 (TopicDetailView.swift:676) | SAME |
| Empty: 路线配置中 + 浏览其他主题 (wxml:385-386, 426-427) | `TopicXcxStoryEmpty` / the route empty state with the same copy | SAME |
| Paywall title 解锁完整体验 (wxml:390) | before: header 待解锁故事 plus a 部分章节参与后解锁 line. Now the header is 解锁完整体验 (G8JT `g8jt.paywall.title`) | FIX → fixed in fe6c9533e |
| Paywall: 解锁后可看全部故事线、答题揭秘(与到店权益), price, 立即解锁 (hidden when closed), 已购？去票夹 (wxml:391-396) | same copy and conditions (TopicDetailView.swift:652-668) | SAME |
| — (MP paywall has no locked-count row) | 未解锁章节 N row (TopicDetailView.swift:652) | FIX-BLOCKED (identifier `topic.lockedChapters` is pinned by `test_w2_07_topic_parity` and `TopicFlowTests`) |
| Route: `cy-route-progress` (bought), map with numbered markers, or the sketch with no coordinates (wxml:403-419) | `TopicRouteMapAndTeamsSection` MapKit map + progress (TopicXcxSections.swift `TopicXcxRouteSection`) | NATIVE-EQUIVALENT (MapKit) |
| 固定路线 / 没有固定路线 + routeNote 「按顺序到站，到一站解锁下一站，全程 N 站，步行约 N 公里，其中 N 站有到店礼。」 / 「有效期内按任意顺序去完 N 家，每家核销一次。」 (wxml:421; topic-motion.js:270-285) | same note and sentence (`routeNoteText`) | SAME |
| Free explore: 参与商家 cards (wxml:422) | merchant cards in the map section | SAME |
| Chapter title `chapLabel`, 直线约 X between stops, seq number, photo, merchant name or stop name, address, business hours, 到店礼 · … (wxml:428-447) | chapter title, 直线约 X, numbered symbol, merchant or stop name, address, hours, gift (TopicXcxSections.swift:652-700) | SAME |
| Stop tap → open location (`goLocation`) | opens Apple Maps (`TopicStopMapsLink`) | NATIVE-EQUIVALENT (Apple Maps) |
| Buy sheet 自玩门票: 「可玩至 … ，不用选场次」, ticket art 城瘾 · 主题门票, option segments, chips, 期间可随时开玩本路线/主题…, 合计, 去结算/选场次 (wxml:509-530) | `TopicSelfPlaySheet` / the self-play destination sheet (TopicDetailView.swift:166-176) | SAME (checked in earlier passes; the sheet and checkout are contextual-flow files, not re-edited) |
| Checkout `cy-self-play-checkout`, pass reveal, seat unlock, result sheet (wxml:532-571) | self-play destination flow (checkout, reveal, wallet hand-off) | SAME (flows owned by the self-play/pass files; not edited here) |
| Session picker `cy-session-picker` with the preferred name (wxml:556) | `TopicSessionSelectionView(preferredTicketName:)` sheet (TopicDetailView.swift:712) | SAME |

## Template detail (pages/templatedetail/templatedetail)

App counterparts: `App/DiscoveryTemplateDetailView.swift`, `App/DiscoveryTemplateDetailParitySections.swift`, `App/TemplateDetailXbChrome.swift`, `App/DiscoveryPlayTemplatePresentationView.swift`. Earlier work: G1 row 2. The MP theme is `theme-dark`, or `theme-merchant` for merchants. The app uses the player domain list styling.

| MP | App | verdict |
|---|---|---|
| Loading `cy-skeleton detail` (wxml:17) | `CYSkeleton(variant: .detail)` (DiscoveryTemplateDetailView.swift:~75) | SAME |
| Refused: `cy-empty` with the server reason + 返回; failure: 玩法没能打开 + retry (wxml:20-21; js:389-398) | `DiscoveryErrorView(failureTitle: "discovery.play.openFailed", showsBackOnRefusal: true)` | SAME |
| Blurred full-screen cover background (wxml:8-11) | none | NATIVE-EQUIVALENT (system list background; ADA "no designed chrome") |
| Head: cover (or the first category's 3D icon), title (fallback 玩法), publisher text, 官方 badge (wxml:30-45) | `TemplateXbHead` with the same cover chain, 玩法 fallback, publisher, 官方 | SAME |
| CTA 应用 / 继续编辑 / 去模板广场选用 + share (wxml:50-55; js:261) | 应用 (`TemplateXbApplyLabel`) + `TemplateXbShareButton` 分享玩法. A readonly link answers 当前身份不能编辑模板. A guest is asked to sign in first | SAME (public scope; the `my` scope labels belong to the member template page) |
| Tabs 详情 / 能力 (js:143-144) | `TemplateXbTabs` | SAME |
| 简介 (topic template: 剧情), 4-line clamp, 更多 / 收起 (wxml:62-71) | `textSection` with the clamp (DiscoveryTemplateDetailView.swift:~143) | SAME |
| 审核反馈：… (own scope) (wxml:73) | `discovery.templateDetail.reviewFeedback` (ParitySections:31) | SAME |
| Stat cards 采用次数 / 评分 / 预计时长 (topic: 章节 / 节点 / 总时长) (js:60-73) | the `.lead` part stat row | SAME |
| 规则: numbered steps, clamp, 更多 / 收起 (wxml:79-101) | numbered `n.circle.fill` steps, 3-step clamp, 更多 / 收起 | SAME |
| 怎么验证: 核验方式 / 节点题面 (wxml:103-119) | `verificationSection` LabeledContent rows | NATIVE-EQUIVALENT (LabeledContent) |
| Chips 难度 X / players (wxml:125-128) | `DiscoveryTemplateDifficultyChips` | SAME |
| 分类与适用场景 3D icons (wxml:130-143) | `sceneSection` icon rail | SAME |
| 所需物料 chips or text (wxml:146-155) | `chipSection` joined with ·, or the text section | NATIVE-EQUIVALENT (one wrapped line instead of chip capsules) |
| 包含内容 / 节点 + 「N 个预览」; gallery with the `validationMethodStr‖publisher` caption, else an edition card (wxml:157-182) | `DiscoveryPlayTemplatePresentationView(part: .contents)` | SAME |
| 创作者说: image, author, text (wxml:184-196) | `part: .creator` | SAME |
| 评价: number, 5 stars, 「N 条来自真实玩家」 / 来自真实到店玩家 (wxml:198-210) | `closingSections` rating row | SAME |
| 能力: rows 方式 (+ 节点预览 chip) / 来源; 展开 / 收起 past 3 chips; 「—」 when empty (wxml:221-243) | `TemplateCapabilityRows` with the same rows | SAME |
| Notice 这是玩法模板，不能直接开团 + 「应用」会把这个玩法复制成你自己的玩法模板… (wxml:249-254) | `DiscoveryTemplateNoticeSection` (`notice.body.mp`) | SAME (the `my`-scope wording belongs to the member template page) |
| 举报 row (wxml:257-258) → 选择举报原因 | `UGCSafetyMenuButton` in the toolbar | NATIVE-EQUIVALENT (toolbar menu) |
| 节点交互预览 sheet: question, input 输入预览答案 / A–D options, 完成预览, 请先作答再完成预览, 「该玩法验证方式为「…」，请报名参与活动后体验。」 (wxml:263-303) | `TemplateNodePreviewSheet` with the same copy | SAME |

## Topic preview (pages/templatedetail/topic-preview/index)

App counterparts: `App/MPGap/PlayerContent/TopicTemplateDeckPreviewView.swift` and `DiscoveryTopicTemplateDeckHost` (DiscoveryTemplateDetailView.swift:~878). Models: `Core/MPGap/PlayerContent/TopicRouteMapAndPreviewModels.swift`.

| MP | App | verdict |
|---|---|---|
| Loading: skeleton 正在加载主题模板 (wxml:7) | `CYSkeleton(label: "discovery.topicPreview.loading")` | SAME |
| Refused: `cy-empty` with the server reason + 返回 (wxml:9) | `DiscoveryErrorView(showsBackOnRefusal: true)` | SAME |
| Failure: the server message or 主题模板加载失败 + 重试 (js:116,138; wxml:10) | before: 主题模板没能打开 (the topic-detail title). Now 主题模板加载失败 (`discovery.topicsFailed`) + 重试 | FIX → fixed in fe6c9533e |
| Overlay nav with no title (wxml:5) | inline title 主题模板预览 (`cyPageTitle`) | NATIVE-EQUIVALENT (a pushed page keeps a short inline title for VoiceOver and back) |
| Fan card stack: swipe, tap the front card to flip; cover card + one card per game/chapter; back = title + numbered steps (… unnumbered) + clock foot (wxml:13-35) | `TabView(.page)` deck, tap to flip (点按翻面 hint), numbered steps, clock foot | NATIVE-EQUIVALENT (paged TabView; flip honours Reduce Motion) |
| Cover failure: `cover-route.svg` (wxml:21) | the same `MPAsset.BannerCover.coverRoute` | SAME |
| Title + check lines (章节 · 节点 / 约 X / 勋章「…」, or the game checklist) with the check icon (wxml:37-43; js:44-54) | `checkLines` with the `check.svg` asset | SAME |
| Intro: description + 第N章 · name / 终章 + guide (wxml:44-50; intro.js) | description + `chapterHeading` + guide (with the text-block fallback) | SAME |
| CTA 查看详情 (secondary) + 用这个模板 (primary) (wxml:53-58) | bottom bar `.bordered` 查看详情 + `.borderedProminent` 用这个模板 | SAME |
| 用这个模板 needs sign-in, then `topic-use-flow.adopt`; readonly answers 当前身份不能编辑模板 | `TopicTemplateUseModel` (readOnly state), copied draft → editor | SAME |
| 用这个模板 visible whenever the page loads | hidden while the topic-template copy write is gated off (`!TopicTemplateUseFactory.isLive`) | FIX-BLOCKED (release gate; capability gates must not be flipped) |

## Topic-template detail (pages/templatedetail/topic-detail/index)

App counterparts: `DiscoveryTopicTemplatePreview` (App/DiscoveryTemplateDetailView.swift:~352-860), `App/TopicTemplateUseSection.swift`, `Core/TopicTemplateUse.swift`.

| MP | App | verdict |
|---|---|---|
| Loading skeleton; refused `cy-empty` + 返回; failure 主题模板没能打开 + retry (wxml:15-20) | skeleton; `DiscoveryErrorView(failureTitle: "discovery.topicTemplate.openFailed")` | SAME |
| Head: cover (bundled topic art, else imgUrl, else the city 3D art), name (fallback 主题模板), author (fallback 创作者), 官方 (wxml:25-38) | before: fallback 未命名主题 and an extra subtitle line. Now name or 主题模板, author or 创作者, 官方; no subtitle | FIX → fixed in 21c761ee1 |
| 用这个模板 + share 分享主题模板 (wxml:41-46) | head row: `TopicTemplateUseSection(compact:)` + `TemplateXbShareButton` 分享主题模板 | SAME |
| Tabs 详情 / 能力 | `TemplateXbTabs` | SAME |
| 剧情: opening clamped to 4 lines, 展开 / 收起 (wxml:57-60) | `DiscoveryClampedText` with 展开 / 收起 | SAME |
| Chapter rows: a bare number unless the name starts with 第, the name, a one-line description (wxml:61-67) | the same rows | SAME |
| Stats 章节 / 节点 / 总时长 (`fmtSec`: 「N 分钟」 / 「N 小时M 分」), none for FREE_EXPLORE (js:186-191) | before: 总时长 used the topic page's 「N时M分」 and floored minutes. Now the `fmtSec` text from rounded minutes (`fmtSecText`) | FIX → fixed in 21c761ee1 |
| 节点 gallery: nodes with an image; name or 节点 N, teaser, credit; tap opens the large image (wxml:78-93) | node rail with the same fallbacks, credits for the first 8, full-screen gallery | SAME |
| 通关勋章: image, name, 走完全部节点时点亮 (wxml:95-106) | Section 通关勋章 with the same copy | SAME |
| 封面 · credit (wxml:107) | `TopicTemplateNodeCredit(isCover: true)` | SAME |
| 能力 summary 模式 / 时间 (可以跨天) / 章节 / 站点 / 玩法 / 总时长 (js:84-97) | `summaryFacts` with the same labels and rules; 总时长 now `fmtSec` | SAME (总时长 text fixed in 21c761ee1) |
| Stop groups: chapter head (number unless 第…, name); free explore flat; a single unnamed group has no head (js:36-67) | same grouping rules | SAME |
| Stop card: number, name or 第 N 站, game pill (shelf prop art or play icon), hookTeaser, 约 N 分钟 (wxml:131-140) | same; before, the card also printed an `interactionType` line when there was no game, which is now gone | FIX → fixed in 21c761ee1 |
| Empty 暂无玩法安排 (wxml:144) | `template.cap.emptyState` 暂无玩法安排 | SAME |
| 采用条件 key/value card (wxml:147-156) | `TopicTemplateAdoptionConditionsSection` | SAME |

## Summary

| screen | SAME | NATIVE-EQUIVALENT | FIX fixed | FIX blocked |
|---|---|---|---|---|
| Topic detail (pages/topic/index/index) | 35 | 21 | 5 | 6 |
| Template detail (pages/templatedetail/templatedetail) | 17 | 4 | 0 | 0 |
| Topic preview (pages/templatedetail/topic-preview/index) | 7 | 2 | 1 | 1 |
| Topic-template detail (pages/templatedetail/topic-detail/index) | 12 | 0 | 3 | 0 |

FIX-BLOCKED:
1. Stat cell 已参加: `playerCount` is not decoded in the Core contract.
2. 详情 路线总站点 row: pinned by tests.
3. 可参加的活动 section: pinned by a UI test; needs an owner decision.
4. 开放状态 section: pinned by `test_w2_07`; needs an owner decision.
5. Reviews empty copy 这条路线还没有评价。 should be 还没有评价: the key is pinned and its value is in the shared catalog.
6. Paywall 未解锁章节 row: pinned by contract.
7. Topic preview 用这个模板 hidden while the copy write is gated: a release gate.

Checks run: `tools/check_l10n.py` (17 problems, the same as the base), `check_missing_string_keys.py`, `check_catalog_coverage.py`, `check_a11y_lint.py`, `check_design_lint.py`, `check_design_consistency.py` and `check_typography_lint.py` all PASS. These ContractChecks pass: w2_07, topic_reviews, signed_in_content_details, topic_selfplay_not_on_sale, route_total_count, fix_r8_mp_first_pc, contextual_selfplay_payment, topic_session_selection and the template contracts. Three fail, and fail the same way on the base: `test_search_map_contracts`, `test_w2_11_play_template` and `test_public_template_totals`. No Swift toolchain was available, so the Swift changes and tests were not compiled.

Part status: DONE - all four screens compared row by row; 9 FIX rows fixed, 7 FIX-BLOCKED (tests, Core contract, release gate, owner decisions).

# G8-journey sub-lane J: journey landing / seats / settle / report / promo, team detail / join

MP truth: `chengyinhub-xcx` `feature/wave2-integrated-1130` (route paths below are relative to it). App files: worktree branch
`parity/g8-journey`. Copy for new rows lives in `Resources/ParityG8JourneyJ.xcstrings`
(`tools/add_parity_g8_journey_j_localizations.py`, `G8JJ`). Tests: `Tests/AppUnitTests/G8JourneyJTests.swift`
(+ the updated `PostGameProjectionTests.testRatingOwnerPrefersTopic`). Earlier lanes' work (G1 `docs/parity-g1/team-journey.md`,
G5 `docs/parity-g5/journey.md`) was re-checked, not redone; a copy-coverage script over the team pages found every MP literal
in the app catalogs except the rows marked below.

Theme note: every page in this lane is a fixed dark (`theme-dark`) player page in the MP, not a route-look page
(STARDUST/PAPER/SURVIVAL/CYBER do not apply). The app draws them in the player domain chrome (`cyDomainScreen(.player)`)
with DesignSystem tokens; that is the approved native rendering and is not re-styled here.

## Journey landing (subpackageJourney/pages/landing/index)

App: `App/JourneyLandingViews.swift` (`JourneyLandingView`, `JourneyDuoView`, `JourneyModeTilesView`),
`App/PlayerJourneyReadBindings.swift` (`PlayerJourneyLandingModel`, `PlayerJourneyProjection.landing`), `Core/JourneyLoopSource.swift`.

| MP | App | verdict |
|---|---|---|
| Loading `cy-empty kind=loading` 加载中 (index.wxml:4, js:86) | skeleton `CYLoadingStateView` (JourneyLandingViews.swift:341) | NATIVE-EQUIVALENT (skeleton instead of a spinner page; ADA bar 5) |
| Bad link (no `k`/`t`): 链接已失效 + 返回 (js:30) | `CYEmptyState` mp.common.linkExpired + action.back (:345-346) | SAME |
| Read refused (any non-200): 链接暂未读取 + 重试 (js:57) | was: a 404 showed 链接已失效 (no retry); now every refused read is `.failed` → `CYErrorState` mp.landing.error 链接暂未读取 + retry (:348; PlayerJourneyReadBindings `landing`) | FIX → fixed in 3de7ec477 |
| Invalid referral / gift state sentences 邀请链接无效 / 邀请链接已过期 / 邀请已撤销 / 这个主题暂不可见 / 邀请人已不可见 / 礼物链接无效 / 礼物链接已过期 / 礼物已被领取 / 礼物已过期 / 礼物已撤回 / 礼物商品暂不可用 (journey-view.js:314-328) | `landingStateText` (PlayerJourneyReadBindings) → `CYStateLayout` (:349-351) | SAME |
| 礼物已被领取 uses the calm `success` art (js:107) | `.invalid(success: true)` → `.notices` layout (:350) | SAME |
| Page title = headline 朋友邀请你一起玩 / 朋友送你一局 / 朋友邀请你同行 / 已领取同行席位 / 礼物已领取 (cy-page-title centred, wxml:3) | `content.headline.text` pageTitle centred (:364) | SAME |
| Duo: inviter avatar / initial / club icon ↔ three travelling dots ↔ “+” or seat number; rings 2.4 s, dots 1.8 s; reduced motion static (wxml:7-24, js:66-84, wxss) | `JourneyDuoView` (:437-498): TimelineView rings + dots, Reduce Motion still; seat number springs in | NATIVE-EQUIVALENT (TimelineView animation of the same beats) |
| Inviter name under the duo (wxml:25) | `Text(verbatim: name)` label/secondary (:368) | SAME |
| Inviter record without nickname → name 朋友 (journey-view.js:337) | was: no inviter drawn at all; now `JourneyPerson(name: nickname ?? 朋友)` (PlayerJourneyReadBindings `landing`) | FIX → fixed in 3de7ec477 |
| Title pill `jn-pill jl-pill` (wxml:26) | headline text in a `Capsule` fill (:369-376) | SAME |
| 怎么玩 header + mode tiles 一起玩 / 各自比 / 各自玩, sub 全队一个分数 / 结束后排名 or the unavailable reason 本主题未开启组队 / 本局规则读取不到 / 暂不可选 / 当前版本暂不支持本主题玩法，请更新后再试 (wxml:28-41, join-view.js) | `JourneyModeTilesView` (:78-172), tiles from `PlayerJourneyProjection.tiles` | SAME |
| Tiles are a radio group when >1, single full-width when 1; tap only switches the rules, light haptic (wxml:31-33, js:134-141) | Button + `.isSelected`, matchedGeometry dot, `cyHaptic(.impactLight)`; one tile is not a button (:130-146) | NATIVE-EQUIVALENT (one tile keeps the card shape instead of the MP row shape; same content) |
| Rules rows 提示 / 进度 / 计分 / 队伍 with on-dot and value 各自 / 全队共享 / 全场共享 / n/m (wxml:42-48) | `GroupBox` + `LabeledContent` with check / circle glyph and VoiceOver on/off value (:100-123) | NATIVE-EQUIVALENT (system GroupBox rows; on/off also spoken) |
| Facts group 邀请 · X 前有效 / 报名 · 已关闭 / 领取 · X 前领取 (wxml:51-55, js:98-111) | `GroupBox` + `LabeledContent` (:380-389) | SAME |
| Seat claimed: facts 席位 · 第 N 席 (js:192) | was: no fact; now `seatClaimedFacts` → 席位 第 N 席 (g8jj.landing.seatNo) | FIX → fixed in 3de7ec477 |
| Primary 去看看 / 领取 / 领取席位 / 查询领取结果 / 自己购买 / 进入本局, busy spinner, success check (wxml:58, morph) | `.borderedProminent` with ProgressView / checkmark, success + warning haptics (:403-419) | NATIVE-EQUIVALENT (system button states) |
| Seat link with a saved, unanswered claim → primary 查询领取结果 on open (js:116-119) | was: always 领取席位; now `JourneyLoopSource.hasPendingSeatClaim` picks `.checkClaimResult` | FIX → fixed in 3de7ec477 |
| Unconfirmed claim → 查询领取结果 + inline 结果还没确认，请稍后查询 (js:175, :204) | was: no message; now mp.seats.unconfirmed under the button | FIX → fixed in 3de7ec477 |
| Refused claim → `res.msg` or 领取失败, seat may offer 自己购买 (js:178-183, :207) | `applyClaim(.refused)` (G1 d4098ad42) | SAME |
| Seat claimed → 进入本局 only when the link has aid / tid (js:193) | was: always 进入本局; now nil without aid/tid | FIX → fixed in 3de7ec477 |
| Gift claimed → headline 礼物已领取, 去看看 only with a target id (js:210-211) | `.giftClaimed(canView:)` | SAME |
| Signed-out claim → requireLogin 登录后领取礼物 / 登录后领取席位, then the claim runs (js:150-155) | sign-in sheet with the reason (G1), and now the claim runs after the sheet closes with a session (`claimAfterSignIn`) | FIX → fixed in 3de7ec477 |
| Gift claims gated in the app | `MPGatedNote` mp.gate.claim App 内暂未开放领取。 when `journeyGiftClaimsEnabled` is off (:400-401) | FIX-BLOCKED (capability gate; owner/commerce decision, brief forbids flipping gates) |
| Inline error `cy-inline-error` under the primary (wxml:59) | `MPInlineError` (:421) | SAME |
| 先逛逛 text link → switchTab home (wxml:60, js:93) | `Button("mp.landing.browse")` → dismiss + root tab home (:422-425, host) | SAME |
| Account switch on show re-reads (js:42-45) | host re-loads when the sign-in sheet closes (`JourneyLandingHost`) | SAME |

## Opening lobby / seats (subpackageJourney/pages/seats/index)

App: `App/JourneyLandingViews.swift` (`JourneySeatsView`, `JourneyInviteSheet`), `App/JourneySeatTransferSheet.swift`,
`App/PlayerJourneyReadBindings.swift` (`PlayerJourneySeatsModel`, `PlayerJourneyProjection.seats`).

| MP | App | verdict |
|---|---|---|
| Title 开局大厅 (wxml:4) | `.navigationTitle(mp.seats.title)` inline (:672) | NATIVE-EQUIVALENT (navigation title, JSEAT-8) |
| No registrationId → 链接已失效 + 返回 (js:29) | `.missing` `CYEmptyState` (:653-655) | SAME |
| Loading 加载中 | skeleton (:650-652) | NATIVE-EQUIVALENT |
| Read failure 席位暂未加载 + 重新加载 (js:65) | `CYErrorState` mp.seats.error + mp.common.reload (:663-665) | SAME |
| 403 → `res.msg` or 席位管理仅购票人可看, no CTA (js:63-65) | `.denied(message)` / mp.seats.denied (:660-662) | SAME |
| (MP sendRequest logs in silently) | signed out → 登录后管理席位 + 登录 (:656-659) | NATIVE-EQUIVALENT (explicit sign-in state instead of the silent login) |
| Topic head: cover then name (wxml:8-11) | `CYCachedAsyncImage` cover strip + headline name (:692-705) | SAME |
| 以 X 身份游玩 · 编辑 row → profile, a11y 以 X 身份游玩，编辑 (wxml:12-17) | GroupBox button row with chevron, G1 a11y label (:706-724) | SAME |
| 一起玩的人 N/M + 邀请 link (when canInvite or invited) (wxml:20-25) | `party()` header, count, 邀请 button (disabled without canInvite) (:820-836) | SAME |
| Party extra tag 等队友加入 (not in MP) | `CYStatusTag("mp.seats.waiting")` when open seats (:828-830) | FIX-BLOCKED (owner: Figma 204:15032 hand-off addition on an approved screen; MP has no such tag) |
| Seat circles: buyer avatar + 房主 badge, taken number, invited dashed number, open “+”, labels 我 / 已核销 / 已占用 / 可邀请 / 已过期 / 等待领取 / 已领取; open seat tappable when canInvite; a11y 第N席 label (wxml:26-38, lobby-view.js) | `seatCircle` (:863-897), tappable Button only for open seats, a11y mp.seats.seatLabel + label (:840-855) | SAME |
| 怎么玩 tiles (≥2 seats, no radio) (wxml:42-51) | `JourneyModeTilesView(selectable: false, showsRules: false)` (:729-731) | SAME |
| (no route facts card in MP) | `JourneyLobbyHowToCard` (:728) — never drawn today because the seats read has no stop/minute facts | NATIVE-EQUIVALENT (hidden; renders nothing without server facts) |
| 去起点 primary (wxml:53-55) | bottom `.borderedProminent` 去起点 + a system confirmation dialog (:790-806) | NATIVE-EQUIVALENT (N-JOURNEY-2 r10 approved native confirm in place of the hold gesture) |
| Inline error above the invited list; kept across re-reads; cleared when a new invite / cancel starts (wxml:59, js:141, :166) | was: every re-read cleared it and a new invite did not; now `render(actionError: phase.content?.actionError)` + `clearActionError()` | FIX → fixed in 360ca415d |
| Invited / taken rows: seat no, `who` or label, expiry `X 前有效`, 撤回 (a11y 撤回第N席邀请) (wxml:60-66) | GroupBox rows; 撤回 in a ⋯ menu (:734-765) | NATIVE-EQUIVALENT (row menu, MC-20 decision) |
| 撤回 confirm: 撤销第 N 席的邀请？ + 2 consequences + 撤销邀请 (danger-actions.js:619-629) | `PlayAreaSeatCancelModal` (:676; PlayAreaPopupSurfaces.swift:85-101) | FIX-BLOCKED (other lane: App/Play* file prints the title with an ASCII “?” instead of “？”) |
| Cancel refused → `res.msg` or 撤销失败; network failure → no message; re-read always (js:167-171) | was: network → 网络异常，请重试, 5xx → 结果还没确认, no re-read; now `applyCancel` | FIX → fixed in 360ca415d |
| Invite refused → `res.msg` or 邀请失败, then re-read (js:149) | was: no re-read; now `load()` after the message | FIX → fixed in 360ca415d |
| Invite unknown → 结果还没确认，请稍后查询 (js:145) | mp.seats.unconfirmed (`applyWrite`) | SAME |
| 可转赠 rows + 转赠给同伴 (a11y 第N席转赠给同伴) → sheet 转赠第 N 席, 称呼 / 手机号, 确认转赠, errors 请填写称呼 / 最多 20 个字 / 手机号格式不对 / 结果还没确认，请再点一次 / 转赠失败 (wxml:67-83, js:177-205) | rows (:766-781) + `JourneySeatTransferSheet` | SAME |
| Invite share layer heading 邀请好友 (share-card js:98) | was: none; now header text (:953) | FIX → fixed in 360ca415d |
| Invite card: darkened cover, eyebrow 邀请 · 和我一起走这条路, title (fallback 一起来玩), `X 邀请你 · 还有 N 个席位`, 城瘾 + mini-program code (share-card wxml:13-24, js:41-53) | was: envelope + title + 来自 X + 还有 N 个席位; now eyebrow, title, inviter line (g8jj.invite.inviterSeats / mp.seats.invite.left), 城瘾 mark (:1012-1030) | FIX → fixed in 360ca415d |
| Card cover image / mini-program code (share-card wxml:14, 23) | envelope symbol art; no mini-program code | NATIVE-EQUIVALENT for the code (iOS shares a universal link, not a WeChat code); cover image FIX-BLOCKED (approved r10 seats-save card art; owner decision) |
| 4 background-colour swatches 换第 N 种底色 (share-card wxml:48-51) | none | FIX-BLOCKED (owner: adds a control to the approved invite card) |
| Primary 发给微信好友 (open-type share, one token per seat) / 正在准备下一席 while no unused token (share-card wxml:54-55, seats js:207-279) | 发给好友 system share with completion (G5 8a006800d); now the wait reads 正在准备下一席 (:967) | NATIVE-EQUIVALENT for 发给好友 (system share sheet, not WeChat only); wait copy FIX → fixed in 360ca415d |
| Channel row (保存图片 etc.) (share-card wxml:56-60) | `ShareLink` 保存图片 of the rendered card + the system share sheet (:972-977) | NATIVE-EQUIVALENT (system share sheet carries the channels) |
| Reload on show, `_loadMe` after the first read (js:36-41) | `reloadOnShow` (host `onAppear` / scenePhase) (G5) | SAME |

## Settle / finish (subpackageJourney/pages/settle/index, utils/share-card.js)

App: `App/JourneyReportViews.swift` (`JourneySettleView`, `JourneyShareCard`), `App/JourneySettlePoster.swift`,
`App/PlayerJourneyReadBindings.swift` (`PlayerJourneySettleModel`), `Core/JourneySettleReview.swift`.

| MP | App | verdict |
|---|---|---|
| Nav title 结算, custom back = previous step (wxml:6, js:259-262) | navigationTitle mp.settle.title; system back leaves; an earlier dot steps back, VoiceOver adjustable (:970-1002) | NATIVE-EQUIVALENT (system back kept, consist-1; step-back via dots) |
| Step dots, a11y 第 N 步，共 4 步 (wxml:8-10) | capsule dots + the same line as a caption (:978-1001) | SAME |
| Missing ids → 链接已失效 + 返回 (js:67-69) | `.missing` (:953-955) | SAME |
| 401 → 登录后查看结算 + 登录 → requireLogin(reason 登录后查看结算) (js:122, :240) | `.auth` state (:956); sign-in now carries the reason | FIX → fixed in d749c0eb9 |
| RUN_NOT_FOUND / run mismatch → 这一局不存在或无权查看, no CTA; other → 结算暂未加载 + 重新加载; not finished → 这一局还没结束 (js:123-136) | `.failed(gone:)` / `.notFinished` (:957-967) | SAME |
| Overview hero: finish medal image or trophy, glow, sparkles (wxml:16-22) | medal image or `checkmark.seal.fill`, radial gold glow, bounce + confetti, Reduce Motion still (:1115-1145) | NATIVE-EQUIVALENT (SF Symbol seal for the trophy art, N-JOURNEY-3) |
| Kicker result 已通关 / 辅助完成 / 已结束 (wxml:23) | `result.label` (:1147) | SAME |
| Title topic name or 本局 (wxml:24) | (:1150) | SAME |
| 本关第 N 名 only with a rank basis (wxml:25) | mp.settle.rank when `rankBasisCount` (:1152-1155) | SAME |
| Cells 分数 (scored, counts up), 节点, 辅助完成 (>0), 开局 桌面完成 / 替代站开局 (wxml:26-31) | (:1156-1196), count-up via `cyNumericRoll` | SAME |
| Ticket mini thumbnail 点击放大 / 保存纪念票根, a11y 查看并保存纪念票根海报 (wxml:33-36) | (:1197-1212) | SAME |
| Finish offer card name + price → navigate (wxml:38-43) | `JourneyFinishOfferCardView` (:1214-1223) with a purchase-gated note | SAME (gated note is the existing commerce gate) |
| Rank step: panel with topic name or 本关 + rank board preset settle (全体 / 队内) (wxml:47-55) | GroupBox with headline + `JourneyRankBoardView` (:1007-1021) | NATIVE-EQUIVALENT (system GroupBox for the drawn sheet) |
| Rate: 这一局怎么样？, five stars (a11y N 星), dims 故事氛围 / 互动玩法 / 路线实景 with 1–5 dots (a11y X N 分), tags 故事好 / 地点选得好 / 谜题有意思 / 路太远 / 提示不够 / 太难了, spoiler checkbox 含剧透内容（标记 [剧透] 折叠防误看）, field 喜欢哪一站？ with N / 500 (wxml:58-84) | rate step (:1261-1316) | SAME |
| Rate errors 先选星级 / 写一句再提交 / 这一局暂时不能评价 / 网络异常，星级和文字已保留，请重试 / 评价暂时无法提交 / server text (js:324-346) | `localError` + `.error` (:1312-1313; `sendRating`) | SAME |
| Rating owner: topic first (type 1), else activity (type 2) (wave2 js:327-332) | was: activity first; now topic first (`ratingOwner`) | FIX → fixed in d749c0eb9 |
| `/api/comment/add` also carries `topicId` / `activityId` (rateWithMeta, js:336-341) | `JourneyLoopSource.rate` sends the six fixed form fields only | FIX-BLOCKED (Core wire contract with a fixed field order and production-lease tests; needs the Core owner) |
| Footer overview 5 秒评价与分享 + 看排行榜 / 完成; rank 评价与分享 + 完成; rate 提交 / 正在提交 + 跳过; share 分享 + 完成 (wxml:105-125) | (:1371-1407) | SAME |
| Submit busy copy 正在提交 (no ellipsis) (wxml:118) | `CYResultButton` loading mp.settle.rate.submitting 正在提交… and done 已提交 | FIX-BLOCKED (shared Localizable key; CYResultButton has no table parameter) |
| 谢谢 pop with star + 去分享, mask does not close (wxml:128-135) | medium-detent sheet, interactive dismiss off (:1053-1092) | NATIVE-EQUIVALENT (owner rule 2 sheet) |
| Share: 帖文 / 故事 segmented, card preview = sent image (wxml:89-93) | `Picker` segmented + `JourneyShareCard` (:1321-1331) | SAME |
| 保存纪念海报 / 正在保存…, toasts 海报生成中，请稍候 / 已保存到相册 / 保存失败，请重试, album alert 需要相册权限 … 去设置 / 暂不 (wxml:94-96, js:426-475) | `JourneySettlePosterSaver` (:1332-1341, :1036-1052) | SAME |
| 推荐下一程 + offer name row, a11y 推荐下一程：X (wxml:97-100) | was: missing on the share step; now a row that opens the offer and tracks the click | FIX → fixed in d749c0eb9 |
| Share card (share-card.js `cardLines`/`draw`): badge medal or 已通关 / result, title ≤24, quote ≤44, 节点 · 分 · 第 N 名, 城瘾 | `JourneyShareCard` (:1582-…) (G5 38a46fc7d) | SAME |
| Share title 主题 · 我通关了，一起来玩 / 一起来玩, referral link issued on tap (js:497-512) | `JourneyIssuedShareButton` + `JourneyShareTitle` (:1399-1404) | SAME |
| Timeline share 城瘾探索纪念 (js:479-495) | none | NATIVE-EQUIVALENT (iOS has no timeline share; noted by G5) |

## Battle report (subpackageJourney/pages/report/index) and rank board (components/rank-board)

App: `App/JourneyReportViews.swift` (`JourneyReportView`, `JourneyMemoryTimeline`, `JourneyRankBoardView`), `App/JourneyFeedbackSheet.swift`,
`App/PlayerJourneyReadBindings.swift` (`PlayerJourneyReportModel`, `rank`, `teams`, `teamMembers`).

| MP | App | verdict |
|---|---|---|
| Title 本局战报 / 主题记录 (legacy) (wxml:3) | navigationTitle (:480-483) | SAME |
| Loading 加载中 (wxml:5) | skeleton (:489) | NATIVE-EQUIVALENT |
| States 链接已失效 + 返回 / 登录后查看战报 + 登录 / 这一局不存在或无权查看 / 403 msg or 暂时不能查看 / 战报暂未加载 + 重新加载 (js:38, 59-67) | (:491-504) | SAME |
| Auth CTA → requireLogin(reason 登录后查看战报) (js:72) | sign-in now carries the reason | FIX → fixed in d749c0eb9 |
| Head: eyebrow `date · topic`, result pill (win style) (wxml:13-16) | eyebrow + result Label with trophy / flag (:559-566) | SAME |
| Grid 完成节点 · 用时 · 解谜分, muted — / 本局不计分 (wxml:17-21) | three tiles (:567-574, :683-708) | SAME |
| 名次 row: rankSub 完成节点数 N, value 第 N 名 / 暂无名次, opens 榜单 sheet (wxml:25-29) | chevron row, hint 打开榜单 (:579-585) | SAME |
| 提示扣减 / 主题背包 N 件 / 本局回忆 / 同行席位 rows (wxml:30-45) | (:586-600) | SAME |
| (no feedback row in MP) | 反馈问题 row → `JourneyFeedbackSheet` (:601-604) | FIX-BLOCKED (owner: U08-02 run feedback is an app-only approved feature) |
| 节点 section: photo thumb (a11y 查看X的照片) → previewImage over all photos, name, mode 已跳过 / 看过答案, score / 不计分 (wxml:49-59) | List section + `JourneyNodePhotoPages` pager (:606-680, :714-746) | NATIVE-EQUIVALENT (paged TabView viewer for wx.previewImage) |
| Footer finished 结算 + 分享 (a11y 分享本局); in progress 刷新结果 (wxml:61-67) | (:616-634) | SAME |
| 榜单 half sheet (wxml:70-75) | `cySheet` NavigationStack titled 榜单 with close (:512-522) | NATIVE-EQUIVALENT |
| 本局回忆 sheet: loading / `res.msg` or 回忆暂未加载 + 重试 / 这一局还没有回忆 / N 人同行 + day-once timeline (wxml:77-100) | `JourneyMemoryTimeline` (:748-…) | SAME |
| (MP memoryView has no privacy / consent lines, L09-153) | was: 照片默认仅自己可见，公开分享需要单独操作 and 同行未授权，不展示他们的照片 drawn; now removed | FIX → fixed in d749c0eb9 |
| Rank board scope segmented (队内 / 全体 / 队伍) + 更多 → 更多榜单 sheet (城市榜 / 国家榜 / 世界榜 / 俱乐部榜) (rank-board wxml:2-7, 49) | Picker + 更多 capsule → List sheet (:221-283) | NATIVE-EQUIVALENT (system sheet for cy-option-sheet) |
| Laurel hero: rank rolls up, 前 N%, team stats 全队完成 / 在岗队员 (wxml:10-26) | (:287-325), numericText roll + light impact | SAME |
| Period 累计 / 本周 hidden for 队内 / 队伍 (wxml:28-30) | (:245-253) | SAME |
| States skeleton / error msg or 榜单暂未加载 / 队伍榜暂未加载 / 队内榜暂未加载 / 队内榜仅本队成员可看 + 重试 / 队内还没有名次 / 这张榜还没有人上榜 (wxml:32-34, js:210-234) | (:255-263; projection) | SAME |
| Basis header 完成节点数 / 完成任务数 / 全队完成任务 + week window (wxml:36-38) | (:330-338) | SAME |
| Rows: rank or —, top-3 tint, avatar or initial (fallback 玩), name (玩家 / 队员 / 队伍), score, mine highlight (wxml:39-44) | rows (:340-357); avatar initial was empty for a nameless row, now first character of 玩家 | FIX → fixed in d749c0eb9 |
| Note `N 局缺少冻结地理，未计入` (wxml:45) | (:358-362) | SAME |
| (no unverified-runs note in MP) | `N 局没有有效报名，未计入排名` (:363-368) | FIX-BLOCKED (owner: K60 contract field shown only by the app) |

## Invites & earnings (subpackageJourney/pages/promo/index)

App: `App/JourneyLandingViews.swift` (`JourneyPromoView`), `App/PlayerJourneyPromoBinding.swift`.

| MP | App | verdict |
|---|---|---|
| Title 邀请与收益 (wxml:3) | `cyPageTitle(mp.promo.title)` (:1122) | SAME |
| Loading / 登录后查看 + 登录 / 收益暂未加载 + 重新加载 (js:47-56) | (:1105-1115) | SAME |
| Sign-in reason 登录后查看收益 (js:63) | was: no reason; now g8jj.promo.signInReason | FIX → fixed in 3a6254b67 |
| Buckets 待确认 / 已确认 / 已标记付款 / 已冲销 with `N 笔` and amount ¥x.xx / 多币种暂不合计 / 未知 (wxml:6-11, journey-view.js:365-387) | `LabeledContent` rows (:1132-1144); an unreadable amount was “—”, now 未知 | FIX → fixed in 3a6254b67 |
| 待核算 · N 笔待核算 (wxml:12) | (:1145-1147) | SAME |
| 成交 section: title (fallback 主题), 来源 N · 已付 N · 退款 N with 未知 (wxml:15-22) | (:1150-1161) | SAME |
| 我的邀请链接: title, `YYYY.MM.DD 到期`, 有效 / 已失效 (wxml:23-31) | (:1163-1174); the date now uses the Beijing day of the timestamp (`expiryDay`), raw prefix only as fallback | FIX → fixed in 3a6254b67 |
| 暂无可核实记录 empty (wxml:32) | (:1175-1177) | SAME |
| Pull-down refresh (js:45) | `.refreshable` | SAME |
| No withdraw button (js:39-40) | none (JPROMO-r11-1) | SAME |

## Team detail (pages/team/detail/index)

App: `App/TeamHomeView.swift` (`TeamDetailView`), `App/TeamPageParityViews.swift`, `App/TeamComponents.swift`,
`App/TeamSeatFactsViews.swift`, `App/TeamOrientBoardView.swift`, `App/TeamReformFlowViews.swift`,
`App/MPGap/AccountPublish/AccountPublishR8Mounts.swift` (applicants), `Core/TeamPagePresentation.swift`, `Core/TeamCoordinator.swift`.

| MP | App | verdict |
|---|---|---|
| Recovery card: label, message, 查询原请求 / 按原输入重试 / 终止尚未执行的请求 + note (wxml:6-15) | `team.checkOutcome` + `teamRecoveryButtons` (TeamHomeView.swift:133-142, :391-427) | SAME |
| Title 队伍详情 (wxml:17) | `appNavigationTitle("team.detail")` | NATIVE-EQUIVALENT |
| Skeleton 正在加载队伍详情 (wxml:18) | `CYSkeleton(.detail)` with the same label (:144-150) | SAME |
| State shell: 当前队伍无法查看 / 队伍暂时不可用 · 请稍后重新加载 / 网络没连上 · 检查网络连接后重试 / 账号状态已变化 + 重新加载 (js:154, 225-258) | `TeamPageStateView` via `blockingState` (:152-158) | SAME |
| Refused read (TEAM_INFO_REFUSED): server text or 无法查看这支队伍, no sub, 返回上一页 (js:228-240) | was: 队伍暂时不可用 + 重新加载; now `blockingState(refused:)` → g8jj.team.refused + 返回上一页 (fallback copy; the app does not keep the read's server sentence) | FIX → fixed in ee35c5662 |
| Refreshing note 正在确认队伍状态… (wxml:24) | inline ProgressView with the loading key (:146-150) | SAME |
| Stale snapshot banner 队伍状态暂未更新 · 已保留上次确认的队伍信息 | `TeamStaleBanner` (:168-170) | SAME |
| Head: status (live), title / X的队伍 / 一起出发的玩家队伍, 公开招募 / 仅邀请 (hidden for a recruiting captain), 当前成员 (member-count.wxs) / 场次开始 or 待定 (wxml:27-35) | `TeamPageHeader` + `TeamPageFacts` (TeamPageParityViews.swift:5-98) | SAME |
| 当前成员 cell only when a count is known (member-count.wxs) | the view still passed the now-optional count to `Text(verbatim:)` (compile error after G5); now the cell is drawn only with a count | FIX → fixed in fd8700ec5 |
| Seats strip: member avatars + 队长 crown, open dashed seats; chips 持有效票 / 票已失效 / 待审申请, invite deadline (wxml:39-53, team-seats.js) | `TeamDetailSeatStrip` + `TeamSeatFactsCard` (:199-202) | SAME |
| Actions (recruiting): 邀请队友, 二维码 (members) / 加入队伍 (non-members) (wxml:55-62) | (:203-219) | SAME |
| Invite share layer (cy-share-card invite: team name, seats left) | `TeamInvitePreview` sheet | SAME (G1) |
| QR sheet 队伍二维码: code image (a11y 队伍小程序码), 正在加载…, error, 加入码 + 复制 (a11y 复制加入码 X), 加入码已复制 (wxml:171-182) | `TeamInviteQRSheetButton` → `TeamInviteQRSection` (:519-536) | SAME |
| Captain 公开招募 switch; flip sends the join-mode command at once (wxml:66-75, js:436-450) | was: flip opened a review sheet first; now `submitDirectly` (review sheet only without a submit authority) (:222-238) | FIX → fixed in 0e86c3d65 |
| (no caption under the switch) | was: footer 陌生人可在附近队伍里申请加入 / 只有拿到邀请链接的人能加入; removed (no helper captions under controls) | FIX → fixed in 0e86c3d65 |
| Join-mode reject line (wxml:74) | `TeamNotice` | SAME |
| 入队申请 · N, skeleton 正在读取入队申请, 入队申请没读到 + 重试, 暂无申请, rows avatar / name / 持本场票 · N 分钟前申请 · X 后失效 / “message”, 拒绝 / 同意 (a11y 拒绝 X / 同意 X) (wxml:77-97) | `TeamDetailApplicantsHost` (:239) | SAME (G1) |
| 队伍成员: 还没有队员, avatar, name or 城瘾玩家, 队长 / 队员, 移出 (a11y 移出队员 X) (wxml:99-112) | (:241-252, TeamComponents `TeamMemberRow`) | SAME |
| 队伍进度: skeleton, 队伍进度加载失败 + 重试 / 请重新登录后查看定向进度 + 登录, 全队已完成 X / Y 个节点, 暂无节点, member × node matrix with 已完成 / 未完成, 全队 row 完成 or n/required (wxml:116-134) | `TeamOrientBoardSection` (TeamOrientBoardView.swift:16-200) | SAME |
| 本场队伍排名: skeleton, 队伍排名加载失败 + 重试, 暂无队伍排名, rank / title · 我的队伍 / done / total (wxml:135-145) | (TeamOrientBoardView.swift:190-235) | SAME |
| 退出并移交队长 / 退出队伍, 解散队伍 (danger) (wxml:149-154) with danger confirms (danger-actions) | `actionButton(.leave/.disband)` + review sheet (:257-263) | NATIVE-EQUIVALENT (review sheet for cy-danger-confirm) |
| (no caption under 退出 / 解散) | was: footer 退队不会退款；如需退票，请在订单中单独处理。; removed (the refund facts are in the confirm consequences) | FIX → fixed in 0e86c3d65 |
| 举报队伍 for non-captains (wxml:155-156) | `TeamReportEntryButton` (:264-266) | SAME |
| Share title team title or 来和我一起组队出发; 队伍邀请已失效 without a code (js:545-553) | invite preview shares with the team title (G1) | NATIVE-EQUIVALENT (share sheet only opens with a valid code, so the 失效 title has no reachable state) |
| (app-only extensions) role / shared-outcome section, team chat management entry | rendered only when the server sends those facts / chat hooks are installed (:267-278) | FIX-BLOCKED (owner: approved app extensions after every MP section) |

## Join team (pages/team/join/index)

App: `App/TeamHomeView.swift` (`TeamDetailView` with `.invitation`), `App/TeamPageParityViews.swift`,
`App/MPGap/AccountPublish/AccountPublishGapViews.swift` (`TeamJoinGapManualCodeSection`), `Core/TeamPagePresentation.swift`.

| MP | App | verdict |
|---|---|---|
| Recovery card (wxml:3-12) | same card (:133-142) | SAME |
| Title 加入队伍 (wxml:17) | `appNavigationTitle("team.invitation")` | NATIVE-EQUIVALENT |
| Skeleton 正在读取队伍邀请 (wxml:18) | `CYSkeleton` with the invitation loading key | SAME |
| Bad links 邀请链接已升级 · 请让队长重新分享新的邀请链接 / 邀请链接不完整 · 请从队长分享的邀请重新进入 + 返回上一页 (js:108-111) | `blockingState` legacy / invalid link (TeamPagePresentation.swift:140-143) | SAME |
| Refused read: server text or 邀请已失效 · 请让队长重新分享 + 返回上一页 (js:161-168) | was: 邀请暂时不可用 · 请让队长重新分享后再试 + 重新加载; now 邀请已失效 · 请让队长重新分享 + 返回上一页 (fallback copy) | FIX → fixed in ee35c5662 |
| Other failures 当前邀请无法查看 / 邀请暂时不可用 / 网络没连上 · 检查网络连接后重试 / 邀请状态暂未更新 · 已保留上次确认的邀请信息 (js:165-182) | `blockingState` / `staleBanner` | SAME |
| Refreshing 正在确认邀请状态… (wxml:24) | inline progress | SAME |
| Code entry: 加入码 field, 粘贴队长给的加入码, 下一步 (a11y 用加入码查找队伍), 加入码不对，检查一下再输 (wxml:26-33, js:210) | `TeamJoinGapManualCodeSection` (G1) | SAME |
| Head: title or 一起出发的玩家队伍 (wxml:35-37) | `TeamPageHeader(.invitation)` (:181-185) | SAME |
| Card: joined seats + open seats, 当前成员 / 加入方式 (公开招募 / 仅邀请), invite deadline (wxml:39-49) | `TeamJoinSeatRow`, `TeamPageFacts(.invitation)`, `TeamSeatFactsCard(invitation:)` (:186-190) | SAME |
| Join error 暂时无法加入 (inline) or join hint (wxml:51-52) | `TeamJoinRetryNotice` / blocker label (:333-345) | SAME |
| Join hint codes incl. INVITE_REVOKED 邀请已失效 and INVITE_EXPIRED 邀请已过期, first code with copy in server order (team-seats.js:5-16, 48-51) | was: only Core's known codes (the two invite codes fell through to later codes or nothing); now `TeamJoinBlockerCopy.first` | FIX → fixed in ee35c5662 |
| Bottom bar: 查看队伍 (a11y 查看已加入的队伍) / 去买这一场的票 / 接受邀请并加入 → 加入中… / 队伍已满 / 队伍已结束 (wxml:53-62) | `invitationActions` (:346-386, :430-445) | SAME |
| Back button (custom goBack) | system back | NATIVE-EQUIVALENT |

## Summary

| screen | SAME | NATIVE-EQUIVALENT | FIX fixed | FIX blocked |
|---|---|---|---|---|
| Journey landing | 13 | 5 | 7 | 1 |
| Seats / opening lobby | 11 | 9 | 6 | 4 |
| Settle (+ share card) | 16 | 5 | 3 | 2 |
| Report + rank board | 13 | 4 | 3 | 2 |
| Promo | 7 | 0 | 3 | 0 |
| Team detail | 16 | 3 | 5 | 1 |
| Team join | 10 | 2 | 2 | 0 |

Part status: DONE - all 7 screens (+ rank board, share card, team utils) compared row by row; 29 FIX rows fixed, 10 FIX-BLOCKED (owner / other lane / Core contract / capability gate); Swift not compiled here

# G8-journey R: the roam home page (`pages/roam/index`)

MP truth: `chengyinhub-xcx` `pages/roam/index.{wxml,js,json}` (1076 / 6223 lines), `utils/wxs/hud-slots.wxs`,
`utils/roam-poi-presentation.js`, `utils/roam-footprint-hint.js` and the components in `pages/roam/index.json`
(`subpackageRoam/components/{roam-place-note, roam-photo, map-weather, roam-place-card, roam-atmos-entry, roam-city-strip}`,
`subpackageRoam/components/cy/{proto-cam, share-card, scene-roam-task-list, scene-qr-citynode}`, `scene-roam-poi-detail`).
Earlier passes were read first and not redone: `docs/parity-g1/roam.md` (the 漫游 tab row: opening, check-in / confirm
failure copy, arrival reasons, consent card, denied state, settle recovery, tools order) and `docs/parity-g5/journey.md`.

How the app splits this one MP page:

- Before a walk (`screen == 'entry-map' | 'intro'`): the r2 native map home `App/NativeR2/MapHome/*` (owned by the
  NativeR2 lane, not editable here) plus the passport sheet `App/RoamBrowserView.swift` → `App/RoamHomeTabsView.swift`.
- During a walk (`screen == 'opening' | 'map'`): `App/RoamLiveSessionView.swift` (full-screen MapKit map + one
  persistent system sheet with the HUD, P-040), `RoamOfficialArrivalSection`, `RoamLiveCardsStrip`, `RoamLiveTopicSheet`,
  `RoamLiveAddressSearch`, `RoamFirstDiscoverySheet`, `App/MPGap/PlayRoam/RoamSessionToolsSheetView.swift` (更多 / 设置 /
  玩法说明 / 清空, not edited) and `RoamRunnerDetailView.swift` (not edited).
- After a walk (`screen == 'arrive'`): `App/RoamFinishReportView.swift`; the share sheet is `RoamHistoryShareView`
  (sub-lane S file, not edited).

Verdict words: SAME, NATIVE-EQUIVALENT (NE), FIX → fixed in `<sha>`, FIX-BLOCKED (reason). Commits: `e75564a22` (copy,
continue, info button, arrival order, passport captions), `47a196e45` (place-card category), `b758a8ad3` (check-in haptic).

## Roam entry map + HUD before a walk (pages/roam/index `entry-map` / `intro`)

App: `App/NativeR2/MapHome/RoamMapHomeView.swift`, `RoamMapHomeSheet.swift`, `RoamMapHomePanel.swift` (NativeR2 lane).
The owner-approved r2 design replaces the MP intro page (ticket swiper + peek strip) with a full-screen MapKit map and
one bottom panel (Apple Maps detents) that holds the same content.

| MP | App | verdict |
|---|---|---|
| Avatar button 打开我的, top left (wxml:83-85) | System tab bar `我的` tab; no avatar in the map home | NE (system tab bar is the account entry on iOS) |
| Page title 漫游 (wxml:87) | Tab title 漫游 (`RootTab.roam`) | SAME |
| Tabs 开始漫游 / 漫游护照 (`cy-tabs`, wxml:88, js:328) | Panel section 开始漫游 (RoamMapHomeSheet.swift:373) + 漫游护照 row that opens the passport sheet (:486) | NE (one panel, passport as a sheet: no custom tab strip) |
| Permission shell 需要定位才能开始漫游 + sub + 去设置 (wxml:89-91) | `nativeR2.mapHome.location.denied` 需要定位才能开始漫游 + 打开设置 (RoamMapHomeSheet.swift:283-288) | FIX-BLOCKED (button copy 打开设置 vs MP 去设置; file is App/NativeR2, other lane) |
| Recovery card 上次漫游需要确认 + sub + 确认漫游记录 (wxml:93-94) | 上次漫游需要确认 / 确认漫游记录 (RoamMapHomeSheet.swift:306) | SAME |
| Map preview, non-interactive, markers tap → entry sheet (wxml:96-101) | Interactive MapKit map, pins select → place card (RoamMapHomeView.swift:118-160) | NE (MapKit map with selection, native gestures) |
| Ticket NO.01 开始漫游 / 继续漫游 (wxml:106-118, js:337) | 开始漫游 / 继续漫游 button (RoamMapHomeSheet.swift:333) | SAME (copy); NE (system button instead of ticket art) |
| Ticket NO.02 打开地图 · 寻找组队 + live teams line (wxml:119-131) | 打开地图 / 寻找组队 row (RoamMapHomeSheet.swift:346-347) | SAME |
| Ticket NO.03 我的队伍 (wxml:132-143) | 我的队伍 row (RoamMapHomeSheet.swift:364) | SAME |
| Swiper dots (wxml:145) | none (rows, not a pager) | NE |
| City strip tab `<城市> · N 处推荐` / 本城推荐 (`cy-roam-city-strip`, wxml:150-153, js:5949) | `roam.cityGuide.tab.inCity` / 本城推荐 (RoamMapHomeSheet.swift:469) | SAME |
| Peek tab 附近活动 (wxml:152) | 附近活动 picker (RoamMapHomeSheet.swift:395-404) | SAME |
| 开启定位 chip when not located (wxml:155) | 开启定位 button (RoamMapHomeSheet.swift:217) | SAME |
| Fold chevron 展开卡片带 / 收起卡片带 (wxml:156) | Panel detents (drag) | NE (sheet detents are the iOS fold) |
| City cards: cover, catLabel tag, name, reason (wxml:159-165) | City guide rows (RoamMapHomeSheet.swift:469-480) | SAME |
| Denied shell 当前内容无法查看 (wxml:169) | `ContentUnavailableView` 当前内容无法查看 (RoamMapHomeSheet.swift:439) | SAME |
| Load error `cy-error` + retry (wxml:170) | 附近信息获取失败 + 重试 (RoamMapHomeSheet.swift:442-444) | SAME |
| Guests read nearby directly (wxml:168 note, 2026-11-14) | Guest sees 登录后查看附近的活动 + 登录 (RoamMapHomeSheet.swift:432-435) | FIX-BLOCKED (ROAM-7: backend must allow anonymous `GET /api/roam/entry/nearby`; NativeR2 file) |
| Entry cards: cover, tag, title, meta / 查看活动详情 (wxml:171-177) | Entry rows with `RoamEntryCardView` (RoamHomeTabsView.swift:243-295) | SAME |
| Loading: two blank cards, label 正在读取附近活动 (wxml:178) | 加载中… progress (RoamMapHomeSheet.swift:429) | NE (system progress with label) |
| Empty: 附近暂无活动 / 打开地图寻找附近活动 (wxml:179) | Same two lines, the second a button (RoamMapHomeSheet.swift:451-454) | SAME |
| Map weather (`cy-map-weather`, rain / snow / fog canvas) | `OwnedMapSceneWeather` (MapWeatherLayer.swift) | NE (WeatherKit + scene overlay) |
| First-entry atmosphere video (`cy-roam-atmos-entry`, wxml:1074-1076) | none | FIX-BLOCKED (needs the remote video asset and an approved motion; owner decision) |
| Bottom tab bar only on the entry page (wxml:1052) | System tab bar; hidden during a walk (`.cyHideTabBar()`, RoamLiveSessionView.swift) | SAME |
| Privacy gate (`cy-privacy-gate`, wxml:1058) | App-level consent flow (outside this page) | NE |

## Entry sheets: activity / place / team (pages/roam/index wxml:12-77)

App: `App/NativeR2/MapHome/RoamMapHomePlaceCard.swift`, `RoamMapHomePlaceNote.swift` (NativeR2 lane) and
`RoamEntryActivitySheet` in `App/RoamHomeTabsView.swift:320-395` (used by the passport browser).

| MP | App | verdict |
|---|---|---|
| Sheet grab + ✕ 关闭弹窗, back 返回 for the team view (wxml:16-24) | System sheet, drag indicator, close button (RoamMapHomeSheet.swift:28) | NE |
| Activity: cover (fallback route art), title, meta / address / 查看活动详情 (wxml:26-30) | Card header + details (RoamMapHomePlaceCard.swift:327-345) | SAME |
| 去报名 / 查看详情 primary (wxml:31) | 去报名 / 查看详情 (RoamMapHomePlaceCard.swift:213, 228) | SAME |
| N 人参加 + faces (wxml:32) | Attendee row (RoamMapHomePlaceCard.swift:347) | SAME |
| 一起参加 · N 队正在招募; team rows `members · 队长审核`; 申请加入 / 报名后申请 (wxml:33-39) | Team rows, 申请加入 / 报名后申请 (RoamMapHomePlaceCard.swift:371-423) | SAME |
| 发起组队 when registered (wxml:41) | 发起组队 (RoamMapHomePlaceCard.swift:364) | SAME |
| 现场动态 · N + photo grid / 还没有现场动态 (wxml:42-46) | 现场动态 / 还没有现场动态 (RoamMapHomePlaceCard.swift:446, 469) | SAME |
| Place: place note (reason + sources), gallery swiper / cover, pin icon + `catLabel · dist`, address, quote, tags, 资料来源 展开/收起, 来源 N, credit, 导航 (wxml:49-70) | Same order in the place card + `RoamMapHomePlaceNote` (RoamMapHomePlaceCard.swift:124-173, 283, 327) | SAME |
| Place card (`cy-roam-place-card`): hero photo + name, address → map, rating / —, distance, 导航, 分享 (component wxml:5-20) | Place card rating cell (RoamMapHomePlaceCard.swift:17-33), 导航 (:283), 分享 (:143) | SAME |
| Team view: faces + members, 申请加入 / 去报名 (wxml:72-75) | Team section (RoamMapHomePlaceCard.swift:371-423) | SAME |

## Roam passport tab (pages/roam/index wxml:178-236, js:728-850)

App: `App/RoamHomeTabsView.swift` `RoamHomePassportView` (:413-), opened from the map home as a sheet.

| MP | App | verdict |
|---|---|---|
| First read: four stats with `—` + five blank tiles (R-02, wxml:180-185) | `—` per stat, tiles redacted and disabled (RoamHomeTabsView.swift:461-466) | SAME |
| Error 漫游护照读取失败 + 重试 (wxml:186) | `RoamExperienceIssue` 漫游护照读取失败 + retry (RoamHomeTabsView.swift:573) | SAME |
| Stats 漫游 / 探店 / 活跃日 / 公里 from `/api/roam/passport/summary` (js:771-776) | Same four, server summary first (RoamHomeTabsView.swift:580-583) | SAME |
| Tile 漫游记录, value `trips 次已完成旅程` from the server summary (js:779) | Caption used the local history count | FIX → fixed in e75564a22 (server trips first, local fallback; `historyTileCount`) |
| Tile 集邮册 `N 张本机邮票` / 本机邮票暂不可读 (js:780) | Count, but a failed local read showed `—` | FIX → fixed in e75564a22 (本机邮票暂不可读) |
| Tile 探索目标 给自己定个小目标 (js:782) | Same (`roam.w208.passport.tile.goals.sub`) | SAME |
| Tile art: newest track / stamp photo, else 3D icon (`cy-roam-photo`, wxml:196-200) | `RoamPassportTileThumbnail` + MP 3D icons (RoamHomeTabsView.swift:624-633) | SAME |
| Only three tiles (history, stamp, goals) | Also 徽章墙 and 时光胶囊 tiles | FIX-BLOCKED (removing two shipped app entries is an owner decision; B62 collection album depends on 徽章墙) |
| Tile tap grows into a big card (`pp-open`, wxml:1062-1070) | `cyHeroSource` / `cyHeroDestination` zoom push (RoamHomeTabsView.swift:440-445) | NE (matched zoom transition, Reduce Motion falls back) |
| Plays: 官方活动 限时任务与奖励 (active event cover), 官方路线 N 条路线 (only with ≥1 route), 发现附近店铺 现在能去哪 (js:786, 807, 842) | Same three, routes after event (RoamHomeTabsView.swift:470-475, 700-720) | SAME |
| Guest: tiles shown, tap asks 登录后查看自己的漫游记录 (js:819) | Tiles listed only when their reader exists | NE (signed-out readers are nil; the account tab handles sign-in) |

## Live roam map + HUD (pages/roam/index `screen == 'map'`, wxml:240-604)

App: `App/RoamLiveSessionView.swift` (map ground :296-390, session sheet :180-260, HUD :750-800, action bar :805-860).

| MP | App | verdict |
|---|---|---|
| Full-screen `free-map` with markers, explore pins, polyline, spark circles (wxml:242-248) | MapKit map with node-level markers + `RoamLiveFogHost` fog (RoamLiveSessionView.swift:304, 336-390) | NE (MapKit) |
| Slow clouds over the map, hidden with reduced motion (wxml:250-253) | none | NE (decorative; the r2 map has the weather scene instead) |
| Fog layers, off when 迷雾 is off (wxml:255-262) | `RoamLiveFogHost(fog: liveFog)`, nil when fog off (:304, :326-329) | SAME |
| Map weather (wxml:263) | `RoamLiveMapWeather` (:180) | NE |
| Brand opening 出发，去发现 / 漫游已开始 / 正在进入附近, logo, beans, emoji burst (wxml:267-288) | `RoamLiveOpeningOverlay` same copy, 0.22 s with Reduce Motion (:638, :1890-1905) | SAME (copy) / NE (motion) |
| Bound-event play header (wxml:296-299) | Official arrival section heads the sheet (:429) | NE |
| Address search 输入地址 (wxml:304-305) | Toolbar 输入地址 → `RoamLiveAddressSearchSheet` (:150, :203) | NE (toolbar search + sheet) |
| Pin count chip when zoomed out (wxml:310) | none; MapKit clusters markers | NE |
| Multi view 附近正在走的人 / 这片街区有 N 个人在点亮 + rows (wxml:318-336) | 更多 → 附近正在走的人 list (RoamSessionToolsSheetView.swift:48, 83-110) | NE (same rows inside the tools sheet) |
| Goal title 继续行走，点亮这片街区 (wxml:546-552) | Section header 继续行走，点亮这片街区 (:764) | SAME |
| Info button 查看玩法说明 on the goal row (wxml:550, 558) | missing (rules only under 更多) | FIX → fixed in e75564a22 (`info.circle` button, label 查看玩法说明, opens 怎么玩) |
| Stats 用时 / 地盘 / 距离（公里）, rolling numbers (wxml:563-570) | Hero distance `距离` + unit 公里 (miles in US), then 用时 / 地盘 (:755-760, :1149) | NE (one hero number + secondary row; same three readings) |
| Idle maptip 原地停留中 (wxml:470-473) | Status tag 原地停留中 (:777) | SAME |
| Sync offline maptip (`syncOfflineText`, wxml:484-487) | `CYStatusOfflineBanner` with the same tracker (:433) | SAME |
| Map-load watchdog 地图没加载出来 · 重试 (wxml:465-467) | MapKit owns tile loading | NE |
| Recovery maptip `<recoveryError> · 确认` / 点亮的格子还没确认 · 确认 (wxml:477-482) | 漫游结果需要确认 / 结果未保存，请重试 / 确认漫游结果 card (:543-566); pending tiles count 同步中的格子 | NE (G1: the app journal reports through one recovery card) |
| Center button 暂停 / 继续, long-press 3 s to end, 松开取消, hold ring (wxml:581-597) | 暂停 / 继续 buttons + 结束漫游 with a confirmation dialog 结束本次漫游? (:810-856, :230-246) | NE (system destructive confirm replaces a hold gesture; VoiceOver-friendly) |
| Left button 更多 opens the drawer (wxml:575-579) | Toolbar 更多 (`ellipsis.circle`) → tools sheet (:166, :207) | NE |
| Right button 拍照 (camera) / 打卡 when a check-in waits (wxml:601-604) | No free camera during a walk; photos come from the check-in sheet 城市贴纸 | FIX-BLOCKED (free walk photos need a session photo list in `RoamLiveRecord`, Core contract; camera itself is lane C's `RoamStampFramingCamera`) |
| Reveal toast when new ground lights up | `CYRevealToast` with Reduce Motion fallback (:714) | SAME |
| Footprint-edge hint 足迹边缘 + 上次的足迹边缘仍留在这里… (wxml:425-435, utils/roam-footprint-hint.js) | none | FIX-BLOCKED (only when `roamNpcEvent` is true; the feature-flag read is not approved (`LaunchFeatureFlagsReader approved: false`) and the hint needs cross-session local tile memory the live record does not keep) |
| Roam prompt 漫游提示 + reviewed line (wxml:439-446) | `G6RoamNPCPromptModifier` bubble (:704) | NE (same reviewed line, no label) |
| Event overlay (see official arrival section) | `RoamOfficialArrivalSection` | see below |

## Nearby shops / visit card / place card during a walk (wxml:356-424, 449-463, 491-536)

App: `App/RoamLiveSessionView.swift` nearby section (:940-1080), `RoamLivePlaceCardFacts` (:1370-1430), `RoamLiveTopicSheet.swift`.

| MP | App | verdict |
|---|---|---|
| Nearby shop card: name, go arrow / 仅浏览 (demo), tag `catLabel · N 米` or 演示点 · 非真实商家 (wxml:360-366) | Shop row: name, `Nm`, 探店打卡 button (:970-1000) | NE (list row); demo seeds do not exist in the app (`roamDemoPois` flag off) |
| 还差 N 米才能打卡 when out of range (wxml:368) | Registered shops showed 再走近 N 米 | FIX → fixed in e75564a22 (还差 N 米才能打卡 for every shop row) |
| Stamp progress 已集 / 未集 · 附近已集 x/y (wxml:370) | none | FIX-BLOCKED (needs each shop's historic `passed` state; the app only knows this walk's confirmations, Core/backend read) |
| Close 关闭附近商家提示 (wxml:371) | Collapse 收起附近 / 展开附近 (`RoamNearbyVisibilityButton`) | NE |
| Shop thumb, name, pager N/M, description (wxml:373-381) | Merchant description row 商家介绍 (:1440-1450) | NE |
| Shop strip: name, distance → open map, 去这儿, visitors faces + label (wxml:504-526) | Shop rows + `RoamShopVisitorsStack` (:978) + 查看主题 (:982) | NE (one list instead of a swiper; 去这儿 = selecting the pin) |
| Merchant layer error `cy-error` (wxml:497) | 附近商家加载失败 + 重试 (:946-963) | SAME |
| No places | 这里暂时没有可发现的地点，继续走走看。(:965) | NE (MP shows nothing; the app explains the empty list) |
| Visit card: catLabel / 附近商家, distance, name, desc, status 正在确认打卡 / 打卡成功 · 可拍照留邮票 (wxml:449-463) | Confirmed shop showed 到点已确认 | FIX → fixed in e75564a22 (打卡成功 · 可拍照留邮票); in-flight state is the disabled button while busy (NE) |
| Check-in success celebration (js:4582) | none | FIX → fixed in b758a8ad3 (system success haptic on a new confirmed shop) |
| Place card title + ✕ 关闭地点提示 (wxml:389-392) | Place selected in the list; system sheet close | NE |
| Gallery swiper / cover (wxml:393-394) | Cover (`RoamEntryCover`, :1379-1385) | SAME |
| 演示点 · 仅浏览（非真实地点）(wxml:396) | n/a (no demo seeds) | NE |
| Meta `catLabel · distText` (wxml:397), catLabel 公园绿地 / 宝藏街道 / 推荐店铺 / 文化地标 (utils/roam-poi-presentation.js:5-24) | Meta said 城市节点 for every type-1 place | FIX → fixed in 47a196e45 (MP category labels); type 2 stays 商家 — FIX-BLOCKED for 合作商家 · 探店 / 商家据点 (`RoamPlace` does not decode `merchantId`, Core) |
| Address → open in Maps (wxml:398) | Address label (:1397-1402) + 导航 host | SAME |
| Body, quote, 资料来源 展开/收起, 来源 N, credit, place note (wxml:399-406) | `RoamPlaceNoteRows` + tags (:1403-1418) | SAME |
| Hint 靠近后可确认地点 when not in reach (wxml:408) | 再走近 N 米 | FIX → fixed in e75564a22 (靠近后可确认地点) |
| Action 确认到点 (wxml:409) | 我到了 | FIX → fixed in e75564a22 (确认到点; the pre-roam rule now names 「确认到点」 too) |
| Done state 已到达 (wxml:411) | 到点已确认 | FIX → fixed in e75564a22 (已到达) |
| 开始挑战 (city nodes), 导航 (wxml:412-413) | Challenge link + external maps host (:1015-1030) | SAME |
| 地点记忆 + text after a confirmed arrival (wxml:415-418) | `RoamPlaceMemorySection` 地点记忆 (:530) | SAME |
| Confirm error + 重试 (wxml:419-422; js:4457-4500) | Per-reason copy `RoamVisitFailureCopy` (:1855-1880) | SAME (G1) |
| Topic half sheet: tag, eyebrow, title, desc, stats, 查看详情 (wxml:612-640) | `RoamLiveTopicSheet` (RoamLiveTopicSheet.swift) | SAME |
| Check-in view: name, sub, 城市贴纸, 今日城市签 (wxml:652-671) | `RoamCheckinSheet` (:1750-1775) | SAME |
| Live cards strip 附近活动与队伍 (wxml:539-545) | `RoamLiveCardsSection` (:427) | SAME |

## Official event overlay (wxml:340-353, js:1940-2040)

App: `App/RoamOfficialArrivalSection.swift`.

| MP | App | verdict |
|---|---|---|
| Eyebrow 官方活动 · 到达验证 + title + ✕ 关闭官方活动提示 (wxml:341-344) | Section header + close (:79-92) | SAME |
| 活动暂停：reason / 等待运营处理 (wxml:345) | `roam.official.pausedReason` / 活动暂停：等待运营处理 (:103-107) | SAME |
| 报名后的到达才计入活动 (wxml:346) | Same (:110) | SAME |
| Mission rows: check, title, description; 验证到达 / 先移动建立会话; 已验证; 自动同步 (wxml:347-352) | Same (:122-150) | SAME |
| Guard order 报名 → 暂停 → 进行中 → 实时定位 → 会话 (js:1953-1973) | Session was checked before location | FIX → fixed in e75564a22 (`verifyBlockKey`, MP order) |
| Feedback 正在确认你是否到达… / 验证成功，已计入本场活动 / reasons (js:1983-2036) | Arrival goes through the reviewed `OfficialParticipationActions` sheet with the 15 MP reasons (G1) | NE |
| Settle rows 活动进度还没确认 / 这次没能计入活动进度 + 漫游已保存… + 重新上报 (wxml:933-937) | V1 report feedback lives in the live sheet, which the finish report replaces | FIX-BLOCKED (the event report state must move out of the list section into the session/AppSession so the settle page can show it and retry; shared AppSession + Core wiring) |

## Tools drawer, settings, clear cache, rules, runner (wxml:677-842)

App: `App/MPGap/PlayRoam/RoamSessionToolsSheetView.swift`, `RoamRunnerDetailView.swift` (read, not edited).

| MP | App | verdict |
|---|---|---|
| Drawer rows 附近正在走的人 / 玩法说明 / 设置 (wxml:680-697) | Same three rows (RoamSessionToolsSheetView.swift:42-63) | SAME |
| Settings 设置: 迷雾 switch, 地图样式 chips, 减少动态效果, 附近的人位置分享 / 正在更新位置分享, 位置权限 开/关, 后台持续定位, 到点提醒, 清空本机缓存 (wxml:714-768) | Toggles, Picker, presence section, three location rows, destructive 清空本机缓存 (:136-215) | SAME (copy, order) / NE (system Toggle / Picker) |
| Toggle toasts 已关闭迷雾 / 已减少动态效果 (js:902-908) | Toggle state is the feedback | NE (G1) |
| Clear confirm 清空本机缓存 + body + 先不清 / 清空 (wxml:700-711) | `confirmationDialog` same copy (:164-170) | SAME |
| Rules 怎么玩: lede, 走近店铺 N 米 (55), two rows, footnote (wxml:775-799) | `RoamLiveHowToView` same copy, 55 m (:287-305) | SAME |
| Runner sheet: avatar ring, name, 正在附近漫游 · since, 地盘 / 探店 / 在走, TA 点亮的店, 打个招呼 / 看 TA 的漫游 (wxml:802-838) | `RoamRunnerDetailView` same copy | SAME |
| Back guard: physical back closes the top sheet first (wxml:11) | System sheet dismissal | NE |

## Sub-scenes hosted by the page (wxml:840-890)

| MP | App | verdict |
|---|---|---|
| `play-activity-detail` scene | `MPReviewedPageScreen("pages/activity/detail/index")` (RoamFirstDiscoverySheet.swift:139) | SAME (G1) |
| `qr-citynode` scene: 这个核销码无法打开 / 返回, 出示给商家扫码领券, `Ns 后自动刷新`, 出码失败 | `RoamCityVoucherCodeView` (sub-lane S) | SAME (G1, S scope) |
| `roam-task-list` scene: search 搜索活动名称或城市, tabs, summary, 活动列表没能打开, stale, 正在更新活动列表…, 全城已点亮 N% | `RoamOfficialTasksView` (sub-lane S) | SAME (G5 S9, S scope) |
| `roam-poi-detail` scene | `RoamItemDetailView` (sub-lane S) | SAME (G1, S scope) |

## First discovery (wxml:957-990)

App: `App/RoamFirstDiscoverySheet.swift`.

| MP | App | verdict |
|---|---|---|
| Title 首次发现, ✕ 关闭首次发现 (wxml:963-964) | Nav title 首次发现, sheet dismiss (:96) | SAME |
| Cover, name, 选一份见面礼 (wxml:966-968) | Same order (:48-61) | SAME |
| 领优惠券 · 到店有礼 / 做微任务 · 赚探索值 / explore day `title || 看看自由探索` · `Nm · 自由探索` (wxml:969-985) | Same three rows (:62-88) | SAME |
| 先继续走 → (wxml:987) | 先继续走 (:92) | SAME |

## Settle / finish report (pages/roam/index `screen == 'arrive'`, wxml:893-955)

App: `App/RoamFinishReportView.swift`.

| MP | App | verdict |
|---|---|---|
| Date line (wxml:896) | 今天 · HH:mm / date + address (:150-170) | SAME |
| `zone · 自由漫游` + ✕ 关闭本次结果 (wxml:897-900) | `%@ · 自由漫游`, fallback 这片街区; Done button with hint 关闭结算页 (:160-175, :125-131) | SAME / NE (Done in the bottom bar) |
| Hero `footprints` 处到达 (wxml:903-904) | Same, rolls up once (:190-205) | SAME |
| Grid 公里 / 用时 / 探索度 / 邮票 / 探索值 (+N) / 勋章（枚）(wxml:905-912) | Same six cells (:210-222) | SAME |
| 这段足迹 + route story (wxml:914-917) | Same (:66-75) | SAME |
| 漫游提示 + prompt when no story (wxml:918-921) | G6 finish line bubble (`G6RoamNPCPromptModifier`) | NE |
| Stamp strip, caption `name || 漫游打卡` (wxml:922-927) | `RoamFinishStampStrip`, caption 漫游打卡 (RoamStampPhotoStrip.swift:91-120) | FIX-BLOCKED (photo names are dropped by `RoamHistoryRecord.photos` in Core, so the caption is always the fallback) |
| Settle error 漫游结果需要确认 / 探索记录尚未确认，暂未结束 + 确认漫游结果 / 重新提交 (wxml:928-931) | Recovery card in the live sheet before the report (RoamLiveSessionView.swift:543-566) | NE (G1) |
| 继续本次探索 after `NOT_FOUND` with the reason line (wxml:932, js:1775) | Button 继续准备本次漫游, no reason | FIX → fixed in e75564a22 (reason line + 继续本次探索) |
| 已确认本次探索值；历史记录不完整… (wxml:933) | App refuses an incomplete settlement (`hasCompleteSettlement`) and shows 部分结果还在确认 | FIX-BLOCKED (Core settlement rule; showing a partial result needs a contract change) |
| Reached places list (wxml:938) | `reachedPlaces` (:255-275) | SAME |
| Route map, empty 这次没有记录到轨迹, button 查看漫游数据 (wxml:939-953) | Route sketch, same empty line, 查看漫游数据 capsule (:285-320) | SAME |
| CTA 分享 + minor 漫游记录 (wxml:955-960) | 分享 + 漫游记录 (:118-124, :325-345); plus medal tiles and 查看全部勋章 (P8) | SAME / NE (P8 medal objects) |

## Share sheet (wxml:996-1047) and share card (`cy-share-card`)

App: `RoamHistoryShareView.swift` (sub-lane S file, read only), `RoamMedalShareView.swift`.

| MP | App | verdict |
|---|---|---|
| Card: map / 今日足迹, 处到达 / km / 探索度, watermark `城瘾 · date` (wxml:1004-1018) | Card 处到达 / 总距离 / 探索度, brand 城瘾 · CityFog (RoamHistoryShareView.swift:126-141) | NE (G1 S scope) |
| Four colour swatches 换第 N 种底色 (wxml:1020-1023) | Template / place / route options | NE (S scope) |
| 谁能看到 公开 / 仅好友 / 仅自己 (wxml:1026-1036) | Same segmented control (:162) | SAME |
| Channels 微信好友 / 朋友圈 / 小红书 / 保存图片 / 发到广场 / 更多 (wxml:1038-1046) | System share sheet, 保存到相册, album guides, 发到广场 (:197-268, :493-497) | NE (WeChat-only channels → system share) |
| `cy-share-card` (activity / topic / medal / shop): ✕ 关闭分享, swatches, 发给微信好友 | `RoamMedalShareView` + `ShareLink` | NE |

## Location permission / consent / not-approved states (js:3044-3070, 3959-3971, 6209-6215)

| MP | App | verdict |
|---|---|---|
| Consent modal 开启实时定位 + body + 同意并开启 / 暂不开启 (js:3050-3053) | Inline card, same title / body / 同意并开启 (RoamLiveSessionView.swift:589-610) | SAME / NE (inline card, no 暂不开启 needed) |
| Denied 未授权定位，无法开启实时漫游 + 在设置里允许使用位置后，再回来开启定位。+ 去设置 (js:3959, 6215) | Same three (:495-502) | SAME |
| Background location note (MP lock-screen promise in the consent body) | 锁屏后仍在记录轨迹 / 暂停或结束漫游即停止定位 (:517-522) | SAME |
| Not approved account | 此账号暂不可使用实时漫游 + hint (:455-458) | NE (app capability gate) |

## Summary

| screen | SAME | NATIVE-EQUIVALENT | FIX fixed | FIX blocked |
|---|---|---|---|---|
| Entry map + HUD before a walk | 14 | 8 | 0 | 3 |
| Entry sheets | 9 | 1 | 0 | 0 |
| Passport tab | 6 | 2 | 2 | 1 |
| Live map + HUD | 6 | 14 | 1 | 2 |
| Nearby shops / visit / place card | 10 | 7 | 7 | 2 (one is the 商家 half of the catLabel row) |
| Official event overlay | 4 | 1 | 1 | 1 |
| Tools / settings / rules / runner | 5 | 2 | 0 | 0 |
| Hosted sub-scenes | 4 | 0 | 0 | 0 |
| First discovery | 4 | 0 | 0 | 0 |
| Settle / finish report | 8 | 2 | 1 | 2 |
| Share sheet / share card | 1 | 4 | 0 | 0 |
| Location permission / consent | 3 | 1 | 0 | 0 |
| **Total** | 74 | 42 | 12 | 11 |

Checks run: `Tests/ContractChecks/test_roam_live_contracts.py`, `test_roam_anniversary_navigation.py`,
`test_roam_history_live_entry.py`, `test_roam_paused_accessibility_ids.py` (passes when run from its own folder; from
the repo root it fails with the same import error as on the base) pass; `tools/check_a11y_lint.py`, `check_a11y.py`,
`check_design_consistency.py`, `check_design_lint.py`, `check_locale_format.py`, `check_catalog_coverage.py` pass.
Failing on the base and untouched by this part: `test_accessibility_hardening_wave.py` (pasteboard in
`PlayerGapViews.swift`), `tools/check_l10n.py` (18 CJK literals in other files plus a G5 table en value),
`tools/check_en_strings.py` (1 blocking BackendErrorCatalog length). No Swift toolchain: not compiled.

Part status: DONE - every screen, sheet and state of pages/roam/index compared; 12 fixes made, 11 rows FIX-BLOCKED (NativeR2 lane, backend, Core contract or owner decision)

# Sub-lane S: roam sub-pages (subpackageRoam) and tools pages (subpackageTools)

MP source: `/home/user/chengyin/chengyinhub-xcx` (feature/wave2-integrated-1130). New copy is in `Resources/ParityG8JourneyS.xcstrings`, written by `tools/add_parity_g8_journey_s_localizations.py` and read through `G8JS`. Tests are in `Tests/AppUnitTests/G8JourneySTests.swift`. This part builds on the G1 roam work (`docs/parity-g1/roam.md`) and the G5 S2/S9 rows. Fix commits: **9a408ec20** (voucher guest gate, session, replay, node card, nearby, citystamp) and **474e64f6f** (POI merchant group).

How to read the tables: the MP column cites paths relative to the MP root, and the App column cites `App/` files. NATIVE-EQUIVALENT means the content is the same and only the control differs, with the reason given. Shared files: `VerificationCodeView.swift` (also used for ticket codes), `RoamExperienceComponents.swift`, `NearbyTeamViews.swift`, `NearbyTeamMapViews.swift` and `NearbyMapDiscoveryView.swift`. Each of these got only small, additive edits that are gated to this feature. Nothing in sub-lane R's roam-home files was edited. The one exception is the `RoamRouteSketchView` empty line: it is now gated by an environment flag, defaults to off, and is unchanged for R's finish report.

## 据点核销码 (subpackageRoam/citynode-code/index)

App: `RoamCityVoucherCodeView` (RoamSubpageParityViews.swift:519) hosts `VerificationCodeView` (city voucher, `autoIssue`).

| MP | App | verdict |
|---|---|---|
| The nav bar appears only in the missing and guest states. Ready, error and loading exit through the voucher ✕ (index.wxml:10) | System navigation bar with back. The node name is the inline title (VerificationCodeView.swift:35) | NATIVE-EQUIVALENT: a NavigationStack back button instead of a custom ✕. The title gives the node context that the MP card loses in embedded mode |
| Missing poiId: cy-empty missing-param 「链接已失效」 + 返回, no retry (index.wxml:12-18) | `CYEmptyState` 链接已失效 + 返回 (RoamSubpageParityViews.swift:534) | SAME |
| Guest: cy-access-gate 「登录后查看」 + 登录, no issue request (access-gate wxml:12, index.js:46) | Was 请重新登录后获取二维码。; now `G8JS` 登录后查看 + 登录 sign-in sheet (VerificationCodeView.swift:172) | FIX → fixed in 9a408ec20 |
| Loading: qr placeholder spinner, aria 二维码加载中 (qr-voucher wxml:16) | `ProgressView` 正在获取实时码… (VerificationCodeView.swift:141) | NATIVE-EQUIVALENT: system ProgressView with the words spoken (P10) |
| Ready: QR with the black 城瘾 logo in the centre (qr-voucher wxml:14,21-27) | Local CoreImage QR, level H, black logo in a white cut-out (VerificationCodeView.swift:210-240) | SAME (drawn from the signed code, never from `qrcodeUrl`) |
| 「Ns 后自动刷新」 countdown (scene-qr-citynode wxml:3) | `roamSub.w208.voucher.countdown` Ns 后自动刷新 (VerificationCodeView.swift:124) | SAME |
| desc 出示给商家扫码领券 (wxml:3) | `roamSub.w208.voucher.desc` (VerificationCodeView.swift:128) | SAME |
| Auto refresh at 0 and on return from background (js:24-31, 55) | `.task(id: scenePhase)` tick, `model.tick()` re-issue (VerificationCodeView.swift:70-80) | SAME |
| Error: no_data icon + 暂时无法生成核销码，请稍后重试 / 网络异常，请稍后重试 + 重试 (js:8,45,52) | ContentUnavailableView with the same two lines + 重试 (VerificationCodeView.swift:143-152, `RoamCityVoucherCopy`) | SAME |
| 核销码二维码没能生成，请重试 when there is no `qrcodeUrl` (js:46) | Not reachable: the QR is drawn locally | NATIVE-EQUIVALENT: the native code never depends on the image URL |
| 核销码有效期未确认，请重新生成 when the TTL is missing (js:48) | A strict receipt decode rejects a missing ttl and shows the issue-failed line | NATIVE-EQUIVALENT: same outcome (error + retry), with the generic line |
| Theme: theme-dark | `cyDomainScreen` player surface | SAME |

## 漫游记录 (subpackageRoam/history/index + scene-roam-history)

App: `RoamHistoryView` (RoamHistoryViews.swift:3), `RoamHistoryParityStrip` / `RoamRunCardParityMeta` / `RoamHistoryToolsRow` (RoamSubpageParityViews.swift), `RoamHistoryRemoteStatusBanner`, and `RoamPassportHistoryView` for the server list.

| MP | App | verdict |
|---|---|---|
| Title 漫游记录 (index.wxml:9) | `.cyPageTitle("roam.experience.history")` 漫游记录 | SAME |
| Guest: access gate 登录后查看 (index.wxml:4) | `RoamPassportSignedOutState` 登录 sheet (RoamPassportHistoryView.swift:16) | SAME |
| Loading 正在读取漫游记录… (scene wxml:3) | `CYSkeleton` with the same label (RoamHistoryViews.swift:44) | NATIVE-EQUIVALENT: skeleton row, same words for VoiceOver |
| Error 漫游记录加载失败 + 重试 (scene wxml:2) | `RoamExperienceIssue` failureTitle `roam.history.loadFailed` + 重试 | SAME |
| Partial remote failure 漫游记录读取失败，当前仅显示已读取记录。点此重试 (wxml:6) | `RoamHistoryRemoteStatusBanner` tappable row (RoamHistoryRemoteStatusBanner.swift:17) | SAME |
| 本机补充记录暂时无法读取 (wxml:7) | `unreadableNotice` + 重试 (RoamHistoryViews.swift:22) | SAME |
| Total: big km in bold italic, then 次漫游 / 家店 / 用时 (h:mm); unknown → — (wxml:9-16) | Big km `.data2XL` + `RoamHistoryParityStrip` (RoamSubpageParityViews.swift:10) | SAME |
| Tools row 那年今日 / 月度回顾 / 导出 with icons calendar/list/download (wxml:18-22) | `RoamHistoryToolsRow` calendar / list.bullet / arrow.down.doc (RoamSubpageParityViews.swift:146) | NATIVE-EQUIVALENT: SF Symbols. 导出 shows only when the owner-only export reader exists (capability gate) |
| Month header `YYYY年M月` above the first card of each month (js:151,183) | `RoamHistoryMonthHead` `.year().month(.wide)` | SAME |
| RunCard: route map (real map when coords exist, sketch otherwise), route icon + `{zone}漫游` / 城市漫游, dateCard `M月D日 周X · 凌晨/上午/下午/晚上`, km / 探店 / 用时, medal stars, N 枚邮票 (wxml:28-48, js:181-196) | `RoamRouteThumbView`, `RoamRunCardTitle`, `RoamRunCardDateLine`, `RoamRunCardParityMeta` (RoamSubpageParityViews.swift:54-140) | SAME |
| Card tap → session page (js:209) | `NavigationLink` → `RoamHistoryDetailView` with zoom hero | NATIVE-EQUIVALENT: a push with matchedGeometry continuity |
| In progress: 正在漫游中 / 结束后收录 / 回到地图 (wxml:53) | `localWalk.noticeKeys` + 回到地图 (RoamHistoryViews.swift:48-52) | SAME |
| Empty: 还没有漫游记录 + 出发第一次漫游 (wxml:54) | `CYEmptyState` same copy, primary (RoamHistoryViews.swift:55) | SAME |
| 加载更多漫游记录 (wxml:55) | `CYLoadMoreRow("roamSub.g1.history.loadMore")` on the server list (RoamPassportHistoryView.swift:126) | SAME |
| Staggered list entry motion (`pmList`) | List insertion; Reduce Motion honoured globally | NATIVE-EQUIVALENT |

## 本次漫游 (subpackageRoam/session/index + scene-roam-session)

App: `RoamHistoryDetailView` (RoamHistoryViews.swift:373), `RoamSessionParityHeader` (RoamSubpageParityViews.swift:187), `RoamSavedRouteReplayView` and `RoamRecordedStats` (RoamExperienceComponents.swift), `RoamSharedFootprintView` for `shareToken` links, and `RoamHistoryShareView` for the share sheet.

| MP | App | verdict |
|---|---|---|
| Title 本次漫游 (index.wxml:8) | `.cyPageTitle("roam.experience.session")` | SAME |
| Subtitle `M月D日 周X · HH:mm` (start time; index.wxml:8, js:170-173) | Was `YYYY年M月D日 周X · 用时`; now `M月D日 周X · HH:mm` from the record start (`ts`) (RoamSubpageParityViews.swift:187-206) | FIX → fixed in 9a408ec20 |
| Loading 正在读取本次漫游 + skeleton (scene wxml:2-3) | `CYSkeleton(.detail, "roam.session.loading")` | SAME |
| Error 这次漫游无法打开 + 重试 (wxml:5) | `RoamExperienceIssue` failureTitle `roam.session.openFailed` | SAME |
| Empty 找不到这次漫游 + 返回漫游历史 (wxml:6) | `CYEmptyState` same copy and action | SAME |
| 本次路线 eyebrow + `dateFull` without a year (wxml:13-14) | Was dated with the year; now `.month().day().weekday()` (RoamHistoryViews.swift:415) | FIX → fixed in 9a408ec20 |
| 回放路线 / 重新回放 / 跳过 (wxml:16-19) | Same keys; system buttons under the sketch (RoamExperienceComponents.swift:438-455) | NATIVE-EQUIVALENT: placement under the map with 44 pt targets |
| Progress bar + 正在沿足迹前进 · N% / 路线回放完成; nothing when idle (wxml:32-36) | Was 正在沿足迹前进 (no %) and an idle 完整足迹 · 可随时回放 line that the MP does not have; now `G8JS` 正在沿足迹前进 · N%, 路线回放完成, and no idle line (RoamExperienceComponents.swift:463-471) | FIX → fixed in 9a408ec20 |
| No track: 这次没有记录到连续轨迹 (wxml:30) | Was 没有已记录的轨迹; the session card now says 这次没有记录到连续轨迹 through `roamSketchSessionEmptyCopy` (RoamExperienceComponents.swift:322-340) | FIX → fixed in 9a408ec20 |
| 这台设备没有本次路线；仅显示平台记录的完成统计 (server fact, wxml:30) | Server facts open `RoamPassportRecordView`: `RoamPassportTrackView` + its boundary line (RoamPassportHistoryView.swift:227-228) | NATIVE-EQUIVALENT: same meaning, on the server-record sheet |
| kv rows 总距离 km / 时长 / 探店 N 家 / 到达 N 处 / 探索度 N% (wxml:39-45) | `RoamRecordedStats` same five rows (RoamExperienceComponents.swift:376) | SAME |
| 解锁奖励: star hex + name + 成就, or 这次没有解锁新奖励 (wxml:47-58) | star.fill + name + 成就; empty line (RoamHistoryViews.swift:422-445) | NATIVE-EQUIVALENT: SF Symbol instead of the drawn hexagon. The app adds a per-medal share and a 勋章收藏 link (approved P8) |
| 点亮地点: icon by cat + name + `catLabel or 点亮`, or 这次没有点亮新地点 (wxml:60-70) | storefront / leaf / mappin + name + 点亮 (RoamHistoryViews.swift:449-462) | SAME. Native records carry no `catLabel`, so the MP falls back to 点亮 as well |
| 分享足迹卡 CTA, hidden on a friend's snapshot (wxml:72-74) | `roam.share.open` 分享足迹卡 (RoamHistoryViews.swift:464) | SAME |
| Shared link states: 正在打开朋友分享的足迹 / 这条足迹无法打开 + 重试 / 这条足迹已不再公开 + 去漫游看看 (index.wxml:11-13) | `RoamSharedFootprintView` (RoamSubpageParityViews.swift:269) | SAME |
| Share sheet 分享足迹卡: card with map, routeName, 已完成本次漫游, date, km / 探索度 / 处到达, 城瘾 · CityFog (index.wxml:21-51) | `RoamHistoryShareView` composer card: eyebrow, 城市漫游, date, 处到达 / 总距离 / 探索度, brand 城瘾 · CityFog | FIX-BLOCKED (shared with sub-lane R): the composer is shared with R's finish-report share and is the approved `CYShareComposer` visual. Switching the title to `routeName` and dropping the year needs an owner call on whether the session card should differ from the finish card |
| 正在生成足迹卡 progress; 足迹卡生成失败，请重试 + 重新生成 (wxml:31,71) | `CYSharePrepareButton` states; `roam.share.renderFailed.session` | SAME |
| 保存到相册; 没有相册权限… (wxml:61-63) | Photo-save controls + Settings route (RoamHistoryShareView.swift:300-340) | SAME |
| 微信分享 / 返回本次漫游 (wxml:64-74) | System share sheet; 完成 toolbar | NATIVE-EQUIVALENT: UIActivityViewController and a sheet dismiss, not WeChat chrome |
| Link line: 当前可见范围为仅自己… / 足迹链接没生成…重试 (wxml:56-58) | `RoamShareLinkRow` / `RoamShareLinkDormantNotice` 足迹链接没生成，朋友点开只能看到漫游首页 | NATIVE-EQUIVALENT: iOS does not publish share links; the dormant line is verbatim |

## 节点详情 (subpackageRoam/poi-detail/index → subpackageMember scene-roam-poi-detail)

App: `RoamPOIDetailHost` → `RoamItemDetailView` (RoamItemDetailView.swift), `RoamPOINodeParityCard` / `RoamPOIUnavailableView` / `RoamPOIMissingView` (RoamSubpageParityViews.swift:435-515), `RoamPlaceExtrasMount` and `ChallengePOIHostView` (the challenge belongs to the PLAYPOI lane).

| MP | App | verdict |
|---|---|---|
| Title from scene-sheet (wxml:1-2) | `RoamItemDetailTitle`: the node name inline, 地点 while unknown | SAME |
| Loading cy-skeleton card ×3 (scene wxml:1) | `CYSkeleton(.detail, "roam.place.loading")` | SAME |
| Error 节点无法打开 + 重试 (wxml:2) | `RoamStatusView` failureTitle `roam.place.openFailed` 节点无法打开 | SAME |
| Unavailable 节点未开放或已下线 + 返回地图 (wxml:3) | Was 据点未开放或已下线; now `G8JS` 节点未开放或已下线 + 返回地图 (RoamSubpageParityViews.swift:494) | FIX → fixed in 9a408ec20 |
| Empty 找不到这个节点 + 返回地图 (wxml:4) | Was 找不到这个据点; now `G8JS` 找不到这个节点 (RoamSubpageParityViews.swift:506) | FIX → fixed in 9a408ec20 |
| Node without a merchant: address + 官方据点 · 免费地点挑战 (wxml:6-8) | Address in 地点详情; the role line `g8js.poi.role` now heads the node card (RoamSubpageParityViews.swift:441) | FIX → fixed in 9a408ec20 |
| 导航 chip for a catalog place; tags (wxml:9-10) | `PlatformExternalMapHost` in 地点详情; 标签 row | NATIVE-EQUIVALENT: system Maps hand-off |
| 店铺相册 / 地点相册 with full photo, n / N counter and a thumbnail strip (wxml:12-19) | `NativeMediaGalleryEntry` (media.destination.poiGallery) | NATIVE-EQUIVALENT: native gallery with a swipe pager |
| Merchant hero: cover, logo avatar, name, business status, cityRole, tags (wxml:20-24) | `RoamPlaceHeaderView` + merchant section rows | NATIVE-EQUIVALENT: P15 header (approved) |
| 招牌主推 card, tappable when actionable (wxml:25-35) | Section 招牌主推 + activity / coupon-wallet link (RoamItemDetailView.swift:353) | SAME |
| Node card badge 漫游 · 到店互动; title `templateTitle or name or —` (wxml:37-38) | badge SAME. The title fell back to 据点任务待确认; now `G8JSPOINodeLines.title` gives — (RoamSubpageParityViews.swift:445) | FIX → fixed in 9a408ec20 |
| 节点已下线，保留历史记录(，已打卡待核销的券仍可出码领取) (wxml:39) | Was 据点已下线…; now `g8js.poi.offline(Voucher)` | FIX → fixed in 9a408ec20 |
| Meta: photo node → 到场拍照，观察答题，收藏勋章, else method label; + · 完成领券 (wxml:40) | Was the method label only; a photo node now shows the MP line (RoamSubpageParityViews.swift:452-456) | FIX → fixed in 9a408ec20 |
| Photo brief + 照片仅作任务凭证，不会自动公开到评价。 (wxml:41-42) | Was missing; now shown on photo nodes | FIX → fixed in 9a408ec20 |
| 拍照步骤已保存，接下来完成观察题。 + 重新拍摄 (wxml:43-44) | In `ChallengePOIHostView` (PLAYPOI lane) | FIX-BLOCKED (other lane): the challenge flow and its local photo progress live in the PLAYPOI challenge host |
| Badge line 完成挑战，收藏本地点探索勋章 / 地点挑战已完成，勋章已进入我的收藏 (wxml:45) | Was missing; now `G8JSPOINodeLines.badgeKey` | FIX → fixed in 9a408ec20 |
| 收藏 / 已收藏 / 处理中… toggle + 收藏状态没有更新 recovery (wxml:46-48) | `RoamPOIActionRows` favourite toggle (RoamItemDetailView.swift:233) | SAME |
| 导航 / 暂无导航 (wxml:49-50) | External-map host / `roamSub.w208.poi.noNavigation` 暂无导航 | SAME |
| 投一张 (wxml:52) | `RoamCheckinStampRows` 城市贴纸 / 今日城市签 | SAME |
| 商家信息无法打开 + 重试 (wxml:55) | `merchantRetrySection` (RoamItemDetailView.swift:286) | SAME |
| `storyTitle or 品牌故事` + description (wxml:57) | Was the story title only when present; now falls back to 品牌故事 (RoamItemDetailView.swift:337-340) | FIX → fixed in 474e64f6f |
| 基本信息: 商家名称 / 品类 / 收费方式 / 营业状态 / 门店地址 (wxml:58) | Header was 商家公开信息 with a bare name; now `基本信息` with a 商家名称 row; 收费方式, status, address and categories were already there (RoamItemDetailView.swift:329-351) | FIX → fixed in 474e64f6f |
| 地点详情: description; 资料来源 展开/收起 (wxml:59-63) | Section 地点详情 + extras photo credit | SAME |
| 玩家评价: `N 分 · N 条评价` / 暂无评分，等你来体验, reviews `name · 已完成挑战`, 删除我的评价, 写评价 sheet 评价据点 (wxml:64-93) | `RoamPlaceExtrasMount` reviews and composer (shared with the nearby place card) | FIX-BLOCKED (other lane / backend): the wave2 per-node review sheet (`/api/comment` for the node, delete own) is not in the app's extras reader. It needs a reviewed write path. G1 covered the nearby place-card review flow |
| Footer 导航 + primary 挑战已完成 / 正在确认 / 现场核验中 / 开始现场核验 / 结果待确认 / 出示核销码 / 继续答题 / 开始挑战 (wxml:77-81) | Header capsule 地点挑战 → challenge host; card status 挑战已完成 / disabled 开始挑战 (was 已完成 / 暂不可打卡); 出示核销码 link (RoamSubpageParityViews.swift:474-486) | FIX → fixed in 9a408ec20 (copy). The pending / re-verify states belong to the challenge host (PLAYPOI lane) |
| Pending check-in recovery: 查询当前状态 / 重新现场核验 (wxml:104-108) | `RoamPOIActionRows` pending state (RoamPOIActions.swift) | SAME (G1 RPOI-3) |
| Choice sheet 选择答案 / 提交 (wxml:94) | Challenge host quiz | SAME (PLAYPOI lane) |

## 附近的队伍 (subpackageRoam/nearby/index)

App: `NearbyTeamsView` (NearbyTeamViews.swift), `NearbyTeamMapViews.swift`, `NearbyMapDiscoveryView.swift`, `RoamNearbyParityExtras.swift`.

| MP | App | verdict |
|---|---|---|
| Back pill beside the capsule (wxml:10-12) | System back | NATIVE-EQUIVALENT |
| Full-bleed free-map with team avatar markers and place pins (wxml:14-20) | `CYMapScaffold` full-bleed map + panel (RNEAR-2/7) | NATIVE-EQUIVALENT: MapKit |
| Filter chips 全部 / 主题队伍 / 地点玩法▾ / 商家▾ (wxml:33-36) | Segmented 全部 / **队伍** / 地点玩法 / 商家 → the team chip now reads 主题队伍 (NearbyMapDiscoveryView.swift:195) | FIX → fixed in 9a408ec20 |
| Dropdown options 全部地点 / 全部商家 + tags from the screen's data (map-layers.js:30) | Was 全部分类 for both; now 全部地点 / 全部商家 by layer (NearbyMapDiscoveryView.swift:206,213) | FIX → fixed in 9a408ec20 |
| Per-option counts in the dropdown (wxml:147) | Menu picker without counts | NATIVE-EQUIVALENT: system menu Picker; counts are visible in the header line |
| 地图 / 列表 icon switch (wxml:40-43) | Toolbar segmented 地图 / 列表 (NearbyTeamMapViews.swift:27) | NATIVE-EQUIVALENT |
| List header `范围 N 公里内 · N 个`, counting every row (wxml:47) | Was `范围 N km 内 · N 支` (teams only); now `G8JS` `范围 N 公里内 · N 个`, teams + discovery rows (NearbyTeamMapViews.swift:121-128, NearbyTeamViews.swift:245) | FIX → fixed in 9a408ec20 |
| List rows: image, name, sub, badge (wxml:48-57) | `NearbyTeamListRow` + `NearbyMapDiscoveryRow` | SAME |
| 附近暂无节点 (wxml:58,71) | `nearby.map.empty` 附近暂无节点 | SAME |
| Load error 当前内容无法查看 / 附近信息获取失败 + 重试 (wxml:61-63) | `NearbyLoadIssueCard` / discovery status rows | SAME |
| Strip header `附近 · N 支队伍 · N 处地点 · N 家商家` / `附近 · 0 个节点` (js:331) | Was 附近的队伍 · N 支在招募; now `G8JSNearbyHeader` (NearbyTeamMapViews.swift:10-25, 136-170) | FIX → fixed in 9a408ec20 |
| Corner controls 范围 / 地图样式 / 我的队伍 · N (wxml:83-88) | `NearbyTeamCornerBar` + range / map-style sheets with toasts | SAME |
| Team half-sheet: heading, faces, members line, notice, primary/secondary, foot, 举报队伍 (wxml:93-113) | `teamCard` + `NearbyTeamReportEntry` 举报这支队伍 | SAME |
| Leader sheet `我的队伍 · {heading}`, 申请加入（N）, 拒绝 / 同意, 暂无申请 (wxml:117-139) | `applicantSection` + `NearbyTeamReviewView` (拒绝「X」的申请？) | SAME |
| POI flip card: chip, photo swiper, 翻面看介绍, 上滑展开, 地点玩法 steps, 小红书, 网上怎么说, 玩家评价, 发布评价, 资料来源 (wxml:153-253) | Discovery row → place detail sheet (`RoamItemDetailView` + `RoamPlaceExtras`): same content as a native sheet | NATIVE-EQUIVALENT: a sheet with detents instead of the flip/expand card (approved native restyle). The content rows are verbatim (G1) |
| proto-cam 开始挑战 camera (wxml:258) | Challenge host camera | NATIVE-EQUIVALENT |
| result-sheet failures (map-team.js:96-125) | `nearby.error.*` / `team.reject.*` toasts | SAME |
| team-recovery-panel (wxml:271) | `NearbyTeamCommandRecoveryPanel` | SAME |
| The header line hides when the layer filter is 地点 / 商家 | The MP strip header always shows (with 0 支队伍) | FIX-BLOCKED (minor, deferred): showing the team count line under a non-team filter changes the `includesTeams` gate that `test_nearby_empty_read_state` pins; left for the nearby owner |

## 城市签 / 城市贴纸 (subpackageRoam/citystamp/index)

App: `RoamCityStampFlowView`, `RoamStampSlipView`, `RoamStampSlipSaveRow`, `RoamStampCameraView` (the camera step).

| MP | App | verdict |
|---|---|---|
| Step ① cam: proto-cam card with ✕ / 全屏 / 翻转 / shutter; 正在打开相机 / 相机没授权… (proto-cam wxml:5-20) | `RoamStampCameraView` pushed first (`openCameraFirst`) with the system camera, permission → 去设置 | NATIVE-EQUIVALENT: native camera page with the system permission flow |
| Nav: 今日城市签 / 城市贴纸 + `date · place` (wxml:19-24) | Inline title by kind + `date · place` line (RoamSubpageParityViews.swift:584-590) | SAME |
| Note header 给下一个来这里的人留一句 + n/30 + photo square (拍一张 / 重拍) (wxml:31-42) | `noteCard` (RoamSubpageParityViews.swift:630) | SAME |
| Textarea placeholder 比如：巷口那家豆浆七点才开，别去早了; aria 留一句给下一个人 (wxml:43-45) | Placeholder SAME. The VoiceOver label was missing; now `g8js.stamp.noteLabel` | FIX → fixed in 9a408ec20 |
| Note meta place · time (wxml:46) | Header line `date · place` | NATIVE-EQUIVALENT: shown once, at the top |
| Mailbox photo, lifts while armed (wxml:50-57) | `MPAsset.Other.mailbox` with scale 1.035 while armed | SAME |
| Hint 把它拖进信箱，或点下面 / 松手，投进去 (js:71,194) | Same keys | SAME |
| 投进信箱 / 换 TA 那张… (js:70,231) | Same keys | SAME |
| 先拍一张 toast when there is no photo (js:230) | 投进信箱 is disabled until a photo exists | NATIVE-EQUIVALENT: a disabled control instead of an error toast |
| Failures 图没传上去 / 没存上 / 换的时候断了，回去重试一次 (js:284-302) | One line: 换的时候断了，回去重试一次 | FIX-BLOCKED (owner gate): the exchange write is owner-gated (`stampExchange`), and `RoamStampExchangeCoordinator` reports one failed phase, so the three MP reasons cannot be told apart without changing the dormant coordinator |
| Print: printer art with screws and the stub after the tear (wxml:78-83) | Not drawn (`N-r11-4` owner decision); `RoamStampPrinterView` kept | NATIVE-EQUIVALENT (approved owner decision) |
| No exchange: reason or 还没有可以换的票 + 你留的那句已经投进去了，等下一个人来换。 (wxml:86-89) | Same (RoamSubpageParityViews.swift:747-752) | SAME |
| Slip 出发 / place / time, 签号, 留签人 这一站的某个人, 留于, photo, 留给你的一句, scratch layer, barcode (wxml:95-125) | Same fields. The barcode strip was dropped (`N-r11-4`) | SAME (barcode: approved owner decision) |
| Tear ≥ 80 pt, 60 % scratch, hints 按住小票，往下拉 / 刮开 TA 留给你的那句 / 收下就走… (js:314,376,439) | Same, plus Reduce Motion / VoiceOver buttons | SAME |
| 保存到相册 + toasts 已存进相册 / 存进相册失败 / 票图没下下来 / 先把小票撕下来 / 这张没有图可存; permission modal (js:443-470) | `RoamStampSlipSaveRow` (G1) | SAME |
| 收下，出发 locked until revealed; 先刮开 TA 留的那句 (wxml:133, js:478) | Same | SAME |

## 我的队伍 (subpackageRoam/my-teams/index)

App: `NearbyTeamsView` with `tab == 1` (NearbyTeamViews.swift).

| MP | App | verdict |
|---|---|---|
| Nav actions 加入码 / 地图 (wxml:10-13) | Toolbar 加入码 link + 地图 button (NearbyTeamViews.swift:111-125) | SAME |
| Title 我的队伍 (wxml:15) | `.cyPageTitle("nearby.mine")` | SAME |
| team-recovery-panel (wxml:16) | `NearbyTeamCommandRecoveryPanel` | SAME |
| Stats row, hidden when all zero (wxml:18-20) | `mineStats` | SAME |
| Segment 我的 / 附近招募 · N (本场招募 in lobby) (wxml:21-24) | Segmented 我的 / 附近招募 · N; lobby through `OrientLobbyTeamsView` | SAME |
| Guest 登录后查看 + 登录 (wxml:27-29) | `NearbyLoadIssueCard` sign-in | SAME |
| Loading skeleton (wxml:31) | `CYLoadingStateView` | SAME |
| 队伍获取失败 · 轻点重试 (wxml:32) | `CYEmptyState` 队伍获取失败 + 重试 | NATIVE-EQUIVALENT: a separate retry button |
| Groups (带队 / 已通过 / 审核中 / 未通过) with cards: faces, name, sub, badge, members, `N 条入队申请` / 申请数没读到, action (wxml:34-49) | `mineSection` groups + `mineRow` + `leaderPendingLine` | SAME |
| 还没有队伍 + 去地图找队伍 (wxml:52-55) | `CYEmptyState` same copy, primary | SAME |
| 附近招募: 正在找附近的队伍… / error · 轻点重试 / rows with 在地图上看 / 附近暂时没有在招募的队伍 (wxml:74-86) | `NearbyRecruitingSection` same copy | SAME |
| Pull-down refresh (json) | `.refreshable` | SAME |

## 官方线路 (subpackageRoam/official-routes/index)

App: `OfficialRouteListView` (OfficialRouteViews.swift:6), `OfficialRouteCard` (E1OfficialRouteParts.swift:73).

| MP | App | verdict |
|---|---|---|
| Title 官方线路 (wxml:7) | Inline nav title 官方线路 | SAME |
| Skeleton feed-card ×3 (wxml:9) | `CYSkeleton(.feedCard)` | SAME |
| 线路加载失败 + 重试 (wxml:10) | ContentUnavailableView same copy; offline variant adds the system offline body | SAME |
| Empty 还没有上架的官方线路 (wxml:11) | Same, plus a 返回地图 button | NATIVE-EQUIVALENT: an extra way back from a dead end; the system back is also there |
| Card: cover when present, name, metaText (wxml:13-20) | `OfficialRouteCard` same | SAME |
| a11y 查看线路 {name} (wxml:14) | `officialRoute.list.open` | SAME |

## 线路详情 (subpackageRoam/official-route/index)

App: `OfficialRouteDetailView` (OfficialRouteViews.swift:89), `OfficialRouteDetailContent` (E1OfficialRouteParts.swift:109).

| MP | App | verdict |
|---|---|---|
| Title `route.name or 线路详情`, subtitle metaText (wxml:31) | Inline title (name / 线路详情); city line + numbers strip (用时 / 距离 / 站点) | NATIVE-EQUIVALENT: the P47 approved numbers strip carries the same meta values |
| Loading, 线路加载失败 + 重试, 这条线路不存在或已下架 (wxml:33-35) | Same three states | SAME |
| Cover (wxml:37) | `E1CoverArt` cover | SAME |
| 节点（N） (wxml:38) | `officialRoute.detail.nodes` | SAME |
| 这条线路还没有节点 (wxml:39) | Same | SAME |
| Node rows: order, name, address, 参考停留 X, 56 pt thumb; tap opens the location (wxml:40-50) | `nodeRow` same, opens Apple Maps | SAME |
| Share (onShareAppMessage, title 城瘾官方线路 fallback) | Toolbar 分享线路 → `CatalogShareCardView` | NATIVE-EQUIVALENT: system share sheet |

## 月度回顾 (subpackageTools/monthly-recap/index)

App: `RoamMonthlyRecapView` (RoamPassportToolsViews.swift:595), `RoamMonthlyRecapDetailView`.

| MP | App | verdict |
|---|---|---|
| Title 月度回顾; login gate (wxml:2-4) | `appNavigationTitle("roam.tools.recap")`; signed-out issue view | SAME |
| ‹ 上个月 · `YYYY 年 M 月` · 下个月 ›, next disabled in the current month (wxml:6-10) | 44 pt circle buttons + `.year().month(.wide)` | NATIVE-EQUIVALENT: system date format (2026年8月) |
| Error `message or 暂时没读到，请重试` + 重试 (wxml:12) | `RoamExperienceIssue` failureTitle 暂时没读到，请重试 | SAME |
| 正在读取当月记录… (wxml:13) | Metric skeleton with the same label | NATIVE-EQUIVALENT |
| Hero N 次路线完成 + 首次地点 / 城市签, hidden when all zero (wxml:16-23) | `RoamRecapShareCard` / `RoamRecapShareFace`, hidden when all zero | SAME (approved hero art) |
| Kind chips 路线 / 首次地点 / 城市签 (wxml:25-28) | Segmented picker | NATIVE-EQUIVALENT |
| 每周{kind} bar chart, max labelled, tap shows a value, only after the last page (wxml:31-40) | `RoamRecapWeekChart` (G5 S2) | SAME |
| Rows `title` + `M/D · kind` (wxml:42-46) | Same rows | SAME. The app row also opens a detail sheet with 查看当前路线; the MP row is static. This app-only extra is kept for the owner to decide |
| 这一类本月没有记录 (wxml:47) | ContentUnavailableView same copy | SAME |
| 读取下一页 (wxml:48) | Same + a11y 读取下一页记录 | SAME |

## 探索目标 (subpackageTools/exploration-goals/index)

App: `RoamExplorationGoalsView` (RoamPassportPrivateToolsViews.swift:578).

| MP | App | verdict |
|---|---|---|
| Title 探索目标 (wxml:5) | Nav title 探索目标 | SAME |
| Error + 重试; 以原操作重试 (wxml:7-10) | `RoamPrivateIssueView` + 核对原请求 / 以原操作重试 | SAME |
| Detail card `metric · state`, big `progress / target`, bar, `start 至 end（不含）`, 收起 / 取消此目标 (wxml:13-22) | `detailSection` same | SAME |
| Cancel modal 取消这个目标？ / 取消目标 / 保留 (js:109) | confirmationDialog same copy | SAME |
| Form: 不同路线数 / 探索自然日数, − N +, 条不同路线 / 个探索日, 时间段 本周 / 本月 / 30 天, 开始 / 结束（不含）, 创建目标 / 先不定 (wxml:25-48) | Segmented + `Stepper` + segmented periods + `DatePicker`s + buttons | NATIVE-EQUIVALENT: a system Stepper (VoiceOver adjustable, with 减少 / 增加 built in) and DatePicker |
| 我的目标 · N 个 (wxml:51) | Section header same | SAME |
| 正在读取… (wxml:52) | Row skeleton | NATIVE-EQUIVALENT |
| Rows `progress / target unit` + state badge + bar + `start – end · metric` (wxml:53-60) | Same | SAME |
| Empty 还没有探索目标 (wxml:62) | `CYEmptyState` same, plus 定一个新目标 when writes are open | NATIVE-EQUIVALENT: the MP FAB action is offered on the empty state too |
| 读取更多 (wxml:63) | `CYLoadMoreRow` + a11y 读取更多目标 | SAME |
| FAB + 定一个新目标 (wxml:65) | Toolbar + (a11y 定一个新目标) | NATIVE-EQUIVALENT |

## 那年今日 (subpackageTools/anniversary/index)

App: `RoamAnniversaryView` (RoamPassportToolsViews.swift:134).

| MP | App | verdict |
|---|---|---|
| Title 那年今日 (wxml:5) | Nav title | SAME |
| Big `M.DD` + 换一天 date field (wxml:6-11) | `pageTitle` M.DD (spoken as a date) + DatePicker 换一天 | NATIVE-EQUIVALENT |
| Error + 重试 (wxml:12) | Issue view + 重试 | SAME |
| Skeleton feed-card ×2 (wxml:13) | Skeleton | SAME |
| Card: `N 年前`, title, `completedAt 完成`, 查看当前路线 (wxml:14-21) | Same rows (RoamPassportToolsViews.swift:267-285) | SAME |
| 这一天还没有回忆 (wxml:22) | Same | SAME |
| 读取更多 (wxml:23) | Same + a11y | SAME |

## 导出探索记录 (subpackageTools/exploration-export/index)

App: `RoamExplorationExportView` (RoamExplorationExportView.swift).

| MP | App | verdict |
|---|---|---|
| Title 导出探索记录 (wxml:6) | Nav title | SAME |
| Error + 重试 (prepare or readNext) (wxml:7) | `RoamPrivateIssueView` retry routed the same way | SAME |
| Range chips 近 30 天 / 今年 / 近一年, 开始 / 结束（不含）, 准备导出 (wxml:10-21) | Segmented + DatePickers + 准备导出 (+ 请选择不超过 366 天的范围。 only when out of range) | NATIVE-EQUIVALENT |
| Progress `N%` + 已读取 a / b 条 + bar (wxml:25-28) | Same | SAME |
| 这个范围内没有记录 (wxml:30) | `CYEmptyState` same | SAME |
| File card 探索记录 · range, N 条 (wxml:31-34) | `LabeledContent` same + the file name | SAME |
| 分享 / 保存到手机 (wxml:37-38) | Share / save pill buttons via the system sheets | SAME |
| 正在读取下一块… / 读取下一块 / 开始读取 / 重新选择范围 (wxml:40-42) | Same | SAME |
| 来源已变化，已有部分不完整，请重新准备 (js:15) | Same | SAME |

## Summary

| screen | SAME | NATIVE-EQUIVALENT | FIX fixed | FIX blocked |
|---|---|---|---|---|
| citynode-code | 7 | 4 | 1 | 0 |
| history | 11 | 4 | 0 | 0 |
| session | 10 | 5 | 4 | 1 |
| poi-detail | 11 | 3 | 11 | 2 |
| nearby | 8 | 6 | 4 | 1 |
| citystamp | 10 | 4 | 1 | 1 |
| my-teams | 11 | 1 | 0 | 0 |
| official-routes | 5 | 1 | 0 | 0 |
| official-route | 5 | 2 | 0 | 0 |
| monthly-recap | 7 | 3 | 0 | 0 |
| exploration-goals | 7 | 4 | 0 | 0 |
| anniversary | 6 | 1 | 0 | 0 |
| exploration-export | 8 | 1 | 0 | 0 |

Checks run here (no Swift toolchain, nothing compiled): the 15 ContractChecks that cite the touched files pass, except `test_category_roam_registration.py` and `test_merchant_station_live_code.py`, which fail the same way on the base. `check_a11y`, `check_a11y_lint`, `check_catalog_coverage`, `check_design_consistency`, `check_design_lint` and `check_typography_lint` pass. `check_l10n` has no findings in these files; its remaining failures are in other lanes' files. `check_en_strings` has the same one blocking item as the base (`g5j.settle.spoiler`). The UI test `RoamSubpageParityFlowTests` now expects the wave2 节点 copy.

Part status: DONE - all 13 screens compared; 21 FIX rows fixed (9a408ec20, 474e64f6f); 5 FIX-BLOCKED (session share card shared with R, PLAYPOI challenge photo step, node review sheet write, nearby header under non-team filters, citystamp failure reasons behind the owner-gated exchange); not compiled (no Swift toolchain)

# Part C — collect: growth, badges, stamps, object cards, pass reveal

MP truth: `/home/user/chengyin/chengyinhub-xcx` (`feature/wave2-integrated-1130`, 3ea519a6). Paths below are relative to
that folder (MP) or to the app repo (App). Prior work read first: `docs/parity-g1/collect.md` (every screen here was
already brought close to the MP in G1), so this part is the row-by-row evidence plus the gaps that were still open.
No Swift toolchain: every fix is source-reviewed and checked with the contract scripts named at the end.

Theme note (applies to every MP page here that sits under `theme-dark`): the app draws these player screens with the
player domain palette (`cyDomainPageBackground`, `CYDomainPalette`) that follows the system appearance, the app-wide
decision recorded in `docs/release/ui-report-ui-f01.md` ("no per-view colour scheme"). That row is
NATIVE-EQUIVALENT on every screen and is not repeated below.

## 成长中心 (subpackageP3/pages/growthcenter/index/index)

App: `App/GrowthCenterView.swift` (`GrowthCenterView`, `GrowthProfileDisc`, `GrowthBadgeMomentRow`),
`App/GrowthCenterComponents.swift` (`GrowthCenterIssueView`, `GrowthCenterMetricRow`).

| MP | App | verdict |
|---|---|---|
| Nav title 成长中心 (index.json:3, `cy-page-title` wxml:8) | `.appNavigationTitle("growth.title")` 成长中心, inline (GrowthCenterView.swift:97) | NATIVE-EQUIVALENT (system navigation bar title instead of the custom nav bar + page title; one title, system back) |
| Not signed in: `cy-empty` no-permission 登录后查看成长记录 + 登录 (wxml:10-13) | `GrowthCenterIssueView(issue: .login)` → `mp.growth.signInRequired` 登录后查看成长记录 + `auth.signIn` 登录 (GrowthCenterView.swift:66, GrowthCenterComponents.swift:40-43, 68) | SAME |
| 403: 当前身份不能查看成长记录 + 刷新 (wxml:11-13) | `mp.growth.denied` + `growth.refresh` 刷新 (GrowthCenterComponents.swift:56, 69) | SAME |
| First load: score skeleton (aria 正在加载积分), footprint row skeletons (正在加载足迹), badge skeleton (正在加载徽章) (wxml:24, 37-38, 65-66) | One `CYSkeleton(.merchantMetric, label: "growth.loading")` 正在加载成长信息… for the whole page (GrowthCenterView.swift:70) | NATIVE-EQUIVALENT (one list skeleton with a spoken label; the three MP skeletons appear together on first load anyway) |
| Score card: avatar (`profile.avatarUrl` or `/images/d_profile.png`) + nickname (wxml:17-21) | `GrowthProfileDisc` (HTTPS avatar via `CYAvatarView`, else `MPAsset.AvatarDefault.dProfile`) + name (GrowthCenterView.swift:172-180, 357-385) | SAME |
| Score value counted up + unit 积分 / EXP (wxml:25, index.js:391, 410) | `GrowthCenterInteger(board.me.score)` `.data2XL` + `growth.unit.point` 积分 / `growth.unit.exp` EXP (GrowthCenterView.swift:124-135) | FIX → fixed in b836aa398 (EXP board unit read 经验 via `u10.growth.unit.exp`; now `growth.unit.exp` EXP). Count-up motion: NATIVE-EQUIVALENT (`.monospacedDigit` value, no count animation; Reduce Motion safe) |
| Rank row 总积分榜 · 第 N 名 / 总积分榜, 查看榜单 › opens the full board (wxml:28-33) | `u10.growth.boardRank %lld` 总积分榜 · 第 %lld 名 / `u10.growth.board` 总积分榜; `NavigationLink` 查看榜单 with the system disclosure (GrowthCenterView.swift:183-205) | SAME (chevron: NATIVE-EQUIVALENT, List disclosure indicator) |
| No rank-percentage text on the score card (wxml:15-34) | App printed `rankPercentage` under the rank row | FIX → fixed in b836aa398 (line removed) |
| Rank read failed: card keeps avatar + name, score line `—` + 积分, 总积分榜 muted, still links to the board (index.js:161, 380-383; wxml:23-31) | Was: a 成长积分 row with the center points + 排行榜加载失败 card. Now: person + `—` 积分 (`growth.points`), then `mp.growth.boardFailed` 排行榜加载失败 with 重新加载, then the 总积分榜 row (GrowthCenterView.swift:143-170) | FIX → fixed in b836aa398 (score line now `— 积分`; the 成长积分 row stays only for the HOLD producer, `issue == .notConfigured`, which the MP does not have). The extra failure line + retry: NATIVE-EQUIVALENT (ADA bar "every error has a retry"; the MP only offers pull-down refresh) |
| 我的足迹 header + Lv.N (only when the center read succeeded) (wxml:36) | `growth.overview` 我的足迹 + `growth.level.value %lld` Lv.%lld when the level is known (GrowthCenterView.swift:250-258) | SAME |
| Footprint rows in order 探索值 N EXP · 徽章 N 枚 · 完成主题 N 个 · 累计距离 N km (growth-overview.js:49-54) | `growth.experience` + EXP, `growth.badgeCount` + 枚, `growth.completedTopics` + 个, `growth.mileage` + km/mi (GrowthCenterView.swift:228-246) | SAME (mi only in a miles locale: NATIVE-EQUIVALENT, locale units) |
| Unavailable source shows `—` (wxml:44-45) | `growth.unknown` — with spoken 未知 (GrowthCenterView.swift:245, 268) | SAME |
| New player, all four counts 0: 我的足迹 section is left out (index.js:512-513) | `footprintEmpty` hides the section (GrowthCenterView.swift:213-225) | SAME |
| Partial read: no visible line, values stay `—` (index.js:501 keeps `overviewError` off-screen) | `mp.growth.overviewFailed` 部分成长数据暂时不可用 + 重新加载 under the rows (GrowthCenterView.swift:248-249) | NATIVE-EQUIVALENT (inline error with retry per ADA bar; same MP copy) |
| 我的徽章 header + count (wxml:51) | `growth.badges` 我的徽章 + count (GrowthCenterView.swift:272-278) | SAME |
| Badge row: icon disc (iconUrl, else first letter), name, date `YYYY.MM.DD` only when unlock time exists (wxml:53-58, index.js:25-30) | `GrowthBadgeMomentRow`: `BoundedMediaThumbnail` or initial, name (`徽章` fallback), `unlockDate` YYYY.MM.DD (GrowthCenterView.swift:388-425) | SAME |
| No badges: star icon + 还没有点亮任何徽章 + 去探索 (wxml:61-64) | `CYEmptyState(systemImage: "star", "mp.growth.badges.empty")` + `growthExplore.openHome` 去探索 (GrowthCenterView.swift:286-302) | SAME |
| Badge read failed: 成长数据没有加载出来 + 重试 (wxml:69-72) | `mp.growth.badgesFailed` + button read 重新加载 | FIX → fixed in b836aa398 (`retryTitle: "action.retry"` 重试; new `retryTitle` on `GrowthCenterIssueView`, GrowthCenterComponents.swift:24-25, 56) |
| Newly lit badges: full-screen `cy-celebrate` + a screen-reader-only status 新徽章已点亮：A、B (wxml:75-76, wxss:53) | `CYCelebrationCenter` badge queue (GrowthCenterView.swift:107, 342-346) + a visible 新徽章已点亮 row (GrowthCenterView.swift:75-87) | Celebration SAME. Visible row: FIX-BLOCKED (the MP line is visually hidden; the app row is pinned by `Tests/AppUITests/GrowthBadgeStampParityFlowTests.swift:25-27`, which this lane may not weaken; owner decision to make it VoiceOver-only via `AccessibilityNotification.Announcement`) |
| Pull-down refresh (index.json `enablePullDownRefresh`) | `.refreshable` + toolbar 刷新 (GrowthCenterView.swift:96-105) | NATIVE-EQUIVALENT (system refresh control; the toolbar button gives VoiceOver/keyboard users the same action) |
| Footprint/badge rows float in, score counts up (page-motion) | List insertion, no stagger; level-up haptic (GrowthCenterView.swift:333-338) | NATIVE-EQUIVALENT (system list transitions; no blocking animation) |
| No share (index.js:541-544) | No ShareLink | SAME |

## 完整排行榜 (subpackageP3/pages/growthcenter/leaderboard/index)

App: `App/GrowthLeaderboardView.swift`.

| MP | App | verdict |
|---|---|---|
| Title 完整排行榜 (wxml:7) | `growth.board.title` 完整排行榜 (GrowthLeaderboardView.swift:108) | SAME |
| Chips 周榜 / 总榜 first (wxml:12-18) | `GrowthBoardChips` segmented Picker `growth.period.week/total` (GrowthLeaderboardView.swift:28) | NATIVE-EQUIVALENT (segmented control, selection haptic) |
| 积分榜 / 成长榜 above when there is no podium (empty / error / first load), below the podium otherwise (wxml:21-28, 119-126) | Top chips when `isAbsentGrowthBoard != false`, else after the podium, trailing (GrowthLeaderboardView.swift:29, 81) | SAME |
| Loading: `cy-skeleton` list ×3 (wxml:46) | `CYSkeleton(.row, label: "growth.board.loading")` (GrowthLeaderboardView.swift:37) | SAME |
| Error: 排行榜加载失败 (+ server message) / 当前内容无法查看, 重新加载 (wxml:33-42) | `mp.growth.boardFailed` / `mp.growth.boardDenied`, server detail, `growth.retry` 重新加载 (GrowthLeaderboardView.swift:43) | SAME |
| Empty: 这张榜还没有人上榜 · 完成一次城市探索即可累计{unit} · 去探索 (wxml:51-61) | `growth.board.empty`, `growth.board.emptyHint %@` with 积分 / EXP, `CYPillButton` 去探索 (GrowthLeaderboardView.swift:46-77) | SAME |
| Podium 2 · 1 · 3: star crown over 1st, gold / pale-gold / bronze ring, place badge, name (探索者 fallback), score + unit (wxml:68-117) | `GrowthLeaderboardPodiumView` order [1,0,2], `star.fill`, `CYColor.medalGold/Silver/Bronze` rings, place disc, name, score + unit (GrowthLeaderboardView.swift:300-345) | SAME |
| Avatar: own photo → Memoji (`memoji-1..3`, rotated by list index) → initial (index.js:9-17, 199-210) | Was: own photo → initial / 匿. Now photo → `GrowthLeaderboardMemoji` (`MPAsset.AvatarDefault.memoji1-3`, `max(index,0) % 3`) (GrowthLeaderboardView.swift:215-250, end of file) | FIX → fixed in b836aa398 (unit test `testLeaderboardMemojiRotatesByListIndex`) |
| Rows 4+: rank number, avatar, name, score + unit; my row highlighted with 我 tag (wxml:129-143) | `GrowthLeaderboardRow` rank, avatar, name, `CYStatusChip` 我, score + unit (GrowthLeaderboardView.swift:86-95, 160-205) | SAME |
| No rank-percentage line on rows (wxml:130-158) | App printed `rankPercentage` under the name | FIX → fixed in b836aa398 (removed) |
| Pinned 我 row only when I am not listed (memberId match), name fallback 我 (view-model.js:19-22, index.js:189-194) | `listed` by `memberID`, `growth.me` fallback (GrowthLeaderboardView.swift:87-99) | SAME |
| Units 积分 / EXP (index.js:176) | `growth.unit.point` / `growth.unit.exp` (GrowthLeaderboardView.swift:201, 338) | SAME |
| Pull-down refresh; board re-enters on switch (wxml:64 animKey) | `.refreshable` + toolbar 刷新; list reload (GrowthLeaderboardView.swift:106-115) | NATIVE-EQUIVALENT (system refresh control; no blocking animation) |

## 收集册 · 勋章 / 徽章墙 (subpackageP3/pages/badge-wall/index/index), incl. enamel pins

App: `App/ObjectBadgeViews.swift` (`ObjectBadgeWallView`, `ObjectBadgeWallBadgeLabel`, `ObjectBadgeDetailView`),
`App/ObjectBadgeWallParityViews.swift` (`ObjectBadgeWallParityHeader`, `ObjectBadgeThreeDEntry`, `ObjectBadgePinGlyph`),
`App/ObjectBadgeTileArtwork.swift`, `App/CollectionAlbumViews.swift` + `App/SessionCollectionAlbumView.swift` (album head),
`App/RoamBadgeWallDestination.swift` (roam entry), `Core/ProfileOrderSourcePresentation.swift` (`ProfileReadIssueCopy.badgeWall`).

| MP | App | verdict |
|---|---|---|
| `album-head`: title 收集册 + chips 勋章 / 邮票 / 藏品, switched in place (components/album-head/index.wxml:4-9) | `CollectionAlbumView` inline title `u10.album.title` 收集册 + `CollectionAlbumHead` segmented 勋章 / 邮票 / 藏品, in-place swap (CollectionAlbumViews.swift:42-61, 92-115) | NATIVE-EQUIVALENT (system inline title + segmented Picker, selection haptic; slide / cross-fade under Reduce Motion) |
| `album-intro` opening (stamps pin, ring stack of 3 cards) only when opened from 我的 with `from=profile` (components/album-intro) | Not drawn | FIX-BLOCKED (new full-screen motion surface launched from the Account tab, which is outside this lane; owner decision) |
| `album-aura` flowing backdrop (wxml:6) | `cyDomainPageBackground` | NATIVE-EQUIVALENT (system page ground; decorative only) |
| Loading: `cy-skeleton` list ×5, 正在加载勋章 (wxml:53-55) | `ProfileReadScreen` skeleton with `badgeWall.loading` 正在加载勋章… (ProfileReadScreen.swift:73-78; ProfileOrderSourcePresentation.swift `badgeWall`) | SAME |
| Signed out: 登录后查看我的勋章 + 登录 (wxml:62-65) | `badgeWall.signIn` + 登录 (ProfileReadScreen.swift:82-94) | SAME (the extra 登录已过期… line is the shared sign-in description: NATIVE-EQUIVALENT) |
| Read failed or 403: 勋章数据没有到达 + 重试, no sub line (wxml:62-65; cy-error sub empty) | Was: 403 → 当前身份不能查看勋章; failure carried 请重试，已保存的信息不会改变。 Now `badgeWall.loadFailed` for both, no detail key, `action.retry` 重试 | FIX → fixed in c23c8592c (`Core/ProfileOrderSourcePresentation.swift` badgeWall copy, a badge-wall-only constant) |
| Partial (wall-v2 ok, medal wall failed): album head + 部分勋章数据未到达，当前结果不完整 + 重试 only; no ring, no list (wxml:13, 48-50, 62-65) | Was: `— / —` count + 收集情况暂时未知… line, the error card with 已显示身份卡… hint, then the identity grid. Now: error card (`profile.badges.partial`, `action.retry`) only (ObjectBadgeViews.swift:64-79, 93-104; ObjectBadgeWallParityViews.swift:21-38) | FIX → fixed in c23c8592c (a server message, when the API sends one, is still shown under the title) |
| Ring: 24 dots lighting up to the lit share, N + 共 M inside, aria 已点亮 N 枚，共 M 枚; no side sentence (wxml:15-22) | `CYAlbumProgressRing` (gold arc, count-up, `collection.ofTotal` 共 M), label 已点亮 N 枚，共 M 枚. Was also followed by 已收集 / 未解锁 count tiles (`CYCollectedLockedSummary`) | FIX → fixed in c23c8592c (tiles removed; spoken label now the MP aria text). Dot ring vs arc: NATIVE-EQUIVALENT (shared DesignSystem ring, Reduce Motion safe) |
| Groups 已点亮 then 未解锁, two per row (wxml:24-26, index.js:29-30) | `Section("profile.badges.unlocked")` / `Section("profile.badges.notUnlocked")`, `LazyVGrid` 2 columns, 1 at accessibility sizes (ObjectBadgeViews.swift:52-56, 92-105, 118-124) | SAME (1 column at AX sizes: NATIVE-EQUIVALENT, Dynamic Type) |
| Tile: badge image / enamel pin / monogram / star; locked greyed but recognisable; name; meta = locked ? (condition or 尚未点亮) : (date or 已点亮) (wxml:30-41) | `ObjectBadgeTileArtwork` (server art, else MP `badge-demo.png`; `cyLockedArt`), name, `meta` (ObjectBadgeViews.swift:171-232). Locked fallback read 未解锁 | FIX → fixed in c23c8592c (`g8c.badgeWall.notLit` 尚未点亮). Date shows 2026年10月1日 / "Oct 1, 2026" instead of 2026-10-01: NATIVE-EQUIVALENT (locale long date, kept from mp-mine r3). Enamel-pin canvas art: the app has no client-drawn pins and falls back to the badge art: NATIVE-EQUIVALENT (no new art assets) |
| Play-side `badgeCode`: scroll to the tile and highlight it 1.6 s, no text (index.js:327-329, `_showFocus`) | Was: a 「X」已在墙上 / 还没点亮 / 这枚不是身份卡… text line under the ring. Now no line | FIX → fixed in c23c8592c (line removed). Scroll + highlight: FIX-BLOCKED (`test_object_badge_wall_layout.py` forbids `.onAppear` / `.task(` in the wall source, which a scroll-to hook needs; owner decision) |
| Empty: 还没有点亮勋章 + 去探索 (switchTab home) (wxml:57-59) | `CYEmptyState(systemImage: "medal", "badgeWall.empty")` + `badgeWall.explore` 去探索 via the root tab switch (ObjectBadgeViews.swift:80-91) | SAME |
| Tap a tile: it flies to the centre, page dims, caption name + meta; tap blank to fly back; tap the medal to spin it in badge-3d; tiles without art open the `bw-sheet` (wxml:68-94, index.js:416-466) | Tap pushes `ObjectBadgeDetailView` with the zoom hero transition from the tile (`cyHeroSource` / `cyHeroDestination`, ObjectBadgeViews.swift:125-142) | NATIVE-EQUIVALENT (system zoom navigation transition from the tile = the fly-to-centre; one detail for both MP paths, back gesture flies it home) |
| Sheet: title = badge name + close; category pill (探索 / 创造 / 组织 / 连接 / 共创, 城市纪念章, 成就徽章); statement / 城市节点点亮奖励; 获得时间 (未点亮 / —); 如何点亮 or 获得条件 only when a condition exists (wxml:69-83, index.js:388-404) | Inline title = badge name; category line; statement; `LabeledContent` 获得时间 / 如何点亮 · 获得条件 (ObjectBadgeViews.swift:295-343) | SAME (system back instead of the close glyph: NATIVE-EQUIVALENT) |
| 查看 3D 徽章 ›: enamel style, or an unlocked badge with a pin glyph (wxml:85) | Toolbar `badgeWall.threeD.open` 查看 3D 徽章 (cube). Was offered for every unlocked identity badge; now only when it has a pin glyph (ObjectBadgeWallParityViews.swift:57-86) | FIX → fixed in c23c8592c. Toolbar placement: NATIVE-EQUIVALENT (primary action) |
| Lit badge haptic: none (MP has no haptics) | `.sensoryFeedback(.success)` on opening a lit badge (ObjectBadgeViews.swift:339) | NATIVE-EQUIVALENT (ADA bar: haptic on a meaningful moment) |
| No refresh control (MP page has no pull-down) | Pull to refresh only, no toolbar ↻ (ObjectBadgeViews.swift:113-114) | NATIVE-EQUIVALENT |
| Roam entry 查看徽章墙 opens the same page | `RoamBadgeWallDestination` → owned wall for the session's roam account, else 路线已变化 state (RoamBadgeWallDestination.swift:3-30) | SAME |

## 3D 徽章 (subpackageP3/pages/badge-3d/index)

App: `App/ObjectBadgeWallParityViews.swift` (`ObjectBadgeShowroomView`, `ObjectBadgeShowroomSceneFactory`, `ObjectBadgeShowroomSCNView`),
`App/ObjectBadgeViews.swift` (`ObjectBadgeRoutePreview`, the static fallback).

| MP | App | verdict |
|---|---|---|
| Header: back + title 徽章 (wxml:7-11) | `.cyPageTitle("badge3d.title")` 徽章, system back (ObjectBadgeWallParityViews.swift:395) | NATIVE-EQUIVALENT (system bar) |
| Missing / bad `img` (not pin): `cy-empty` missing-param 链接已失效 + 返回 (wxml:13, index.js:66-69) | The showroom is only reached from the detail toolbar; an enamel medal without art draws the medallion placeholder | FIX-BLOCKED (the MP opens a dead 链接已失效 page for an enamel medal with no art; owner decision whether the app should hide the entry or show that state) |
| Loading: 正在准备 3D 徽章… / 正在准备发光徽章… (glow) (wxml:32) | `CYSkeleton(.detail, label: badge3d.loading / badge3d.loading.glow)` (ObjectBadgeWallParityViews.swift:384-391) | SAME |
| Stage: enamel WebGL turntable / pin spin (tap = turn, drag) / glow dot engine (wxml:18-26) | SceneKit medallion turntable or a GLB scene, drag to rotate (`ObjectBadgeShowroomSCNView`, ObjectBadgeWallParityViews.swift:342-345) | NATIVE-EQUIVALENT (SceneKit turntable; one native renderer for all three styles; Reduce Motion stops the idle spin) |
| Name under the stage unless it is the 徽章 placeholder (wxml:29) | Was: always the name. Now `shownName` hides 徽章 / blank (ObjectBadgeWallParityViews.swift:347-353) | FIX → fixed in 68dc55292 (unit test `testShowroomHidesPlaceholderName`) |
| Subtitle when given (wxml:30) | `parameters.subtitle` caption (ObjectBadgeWallParityViews.swift:354-358) | SAME |
| Hints: 已减少动态效果 under Reduce Motion, and 点一下转一圈，左右拖动 for the pin — two separate lines (wxml:31-32) | Was: one or the other. Now both lines (ObjectBadgeWallParityViews.swift:362-375) | FIX → fixed in 68dc55292 |
| Not ready in 3 s (6 s pin) / unsupported → static image + 静态预览, aria "{name}，{sub}，静态预览" (wxml:16, 32; index.js:182-223) | `.twoDFallback` → `ObjectBadgeRoutePreview`: image, name (not 徽章), subtitle, `badge3d.toggle.static` 静态预览, same spoken label (ObjectBadgeViews.swift:354-407) | SAME |

## 集邮相机 (subpackageP3/pages/stamp-camera/index/index)

App: with the default `NativeR2Flags.freeExplore` on, the page is `App/NativeR2/FreeExplore/NativeStampCaptureView.swift`
(NativeR2 lane, not editable here); the camera it presents is this lane's `RoamNativeStampCamera` →
`RoamStampFramingCameraController` (`App/RoamStampCameraView.swift:340-348`, `App/RoamStampFramingCamera.swift`).
`RoamStampCameraView.legacyBody` is the `-nativeR2.freeExplore NO` fallback.

| MP | App | verdict |
|---|---|---|
| Opens straight into the viewfinder (wxml:9-15) | `onAppear` → `requestCamera()` → full-screen `RoamNativeStampCamera` (NativeStampCaptureView.swift:75-92) | SAME |
| Page dimmed black around a rounded viewfinder card (wxss:6-8) | Black ground, 20 pt rounded preview. Was `.systemBackground` | FIX → fixed in 085e5990a (RoamStampFramingCamera.swift:33-34) |
| ✕ round dark button top left, aria 关闭取景框 (wxml:17-20, wxss:10-12) | Was the text button 取消. Now `xmark` on a 50 % black disc, 44 pt target, spoken `g8c.stampCamera.close` 关闭取景框 (RoamStampFramingCamera.swift:56-60, 81) | FIX → fixed in 085e5990a |
| Crop percentage `NN%` centred over the viewfinder, pinch changes it (wxml:22-24, index.js:73-104) | Was under the card. Now centred over the preview, white with a shadow; pinch adjusts (RoamStampFramingCamera.swift:41-44, 93) | FIX → fixed in 085e5990a |
| No helper caption on the viewfinder | Was 拍摄前双指缩放或调整滑杆，中央 4:5 范围将成为邮票。 under the slider. Now only the status lines (portrait / capturing / retry) (RoamStampFramingCamera.swift:114-121) | FIX → fixed in 085e5990a (ADA bar: no helper captions) |
| (no slider) | `UISlider` 取景范围 under the card (RoamStampFramingCamera.swift:37-40, 97) | NATIVE-EQUIVALENT (VoiceOver-adjustable, one-hand alternative to the pinch) |
| Shutter: 62 white circle + 4 px translucent ring, centred inside the card's bottom edge, aria 拍照 (wxml:33-34, wxss:13-15) | Was a full-width filled 拍照 button. Now a 70 pt white circle with a 4 pt 45 % white ring at the card's bottom, spoken 拍照, dimmed while busy (RoamStampFramingCamera.swift:48-53, 94-95, 112) | FIX → fixed in 085e5990a |
| Camera failed: 相机没能启动 + 去设置里开启 / 返回上一页 inside the card (wxml:26-30, index.js:109-115) | Denied: 相机未开启 + 到“设置”里允许相机… + 打开设置 + 返回; failure: `media.stamp.cameraIssue` 相机没能启动 + 返回 (NativeStampCaptureView.swift:36-50, 103-111) | FIX-BLOCKED (NativeR2 lane file: the denied title / message and 打开设置 should read 相机没能启动 / 去设置里开启) |
| Review: shot in the card, 重拍 + 存入集邮册 (存入中…) (wxml:40-43) | Review form with the photo, status row; toolbar 重拍 / 存入集邮册 (NativeStampCaptureView.swift:116-128, 288-302) | NATIVE-EQUIVALENT (cancel / confirm toolbar actions) |
| Footer under review: none | 照片会裁成 4:5，存入集邮册前可以先看一眼。 (NativeStampCaptureView.swift:139-145) | FIX-BLOCKED (NativeR2 lane: helper caption not in the MP) |
| Save failed: inline error titled 照片还没上传 / 本次入册未提交 / 入册结果待确认, sub = server text or 照片上传失败，请重试 / 保存失败，请重试 / 保存结果待确认，请重试, button 重试 (wxml:36-38, index.js:340-416) | Status row shows `media.stamp.phase.p3.failed.upload/create` 照片上传失败，请重试 / 保存失败，请重试; 存入集邮册 again in the toolbar | FIX-BLOCKED (NativeR2 lane: no title line, no 待确认 wording, no 重试 button) |
| Pending create replayed with the same idempotency key on reopen; 请先确认上次入册结果 blocks 重拍 (index.js:47-53, 329-333) | `RoamStampCaptureCoordinator.pending` + 存入集邮册 (create) retry with the same key | SAME |
| Success: toast 已入册, then `redirectTo` the stamp album after 600 ms (index.js:396-401) | Seal bounce + 盖章成功，算你来过 island with 查看入册结果; no auto-open (NativeStampCaptureView.swift:129-137, 376-393). The legacy view does open the album after 600 ms | FIX-BLOCKED (NativeR2 lane: MP copy 已入册 and the automatic hand-off to the album) |

## 收集册 · 邮票 / 集邮册 (subpackageP3/pages/stamp-album/index/index)

App: the 邮票 segment of `SessionCollectionAlbumView` opens `RoamAlbumMetadataDestination` / `RoamStampAlbumView`
(`App/RoamStampViews.swift`, sub-lane R/S), which with `NativeR2Flags.freeExplore` renders
`App/NativeR2/FreeExplore/NativeStampAlbumView.swift` (NativeR2 lane). This lane owns only `App/StampAlbumParityViews.swift`
(used by the legacy content). Every FIX here is therefore blocked.

| MP | App | verdict |
|---|---|---|
| `album-head` 收集册 + 勋章 / 邮票 / 藏品 (wxml:11) | `CollectionAlbumView` head (see 勋章 section) | NATIVE-EQUIVALENT |
| (no tabs) | 我的 / 收到的 segmented tabs (NativeStampAlbumView.swift:41-51) — the scene-roam-stamp-album page's tabs | FIX-BLOCKED (NativeR2 lane: the P3 album page has no 收到的 tab) |
| Count: big `N` + small 枚, only after a read and when N > 0 (wxml:14-17) | `roam.album.sub %lld` 共 N 枚 small secondary line, N > 0 only (NativeStampAlbumView.swift:143-150). `StampAlbumTotalHeader` (big N + 枚) exists in StampAlbumParityViews.swift:4-29 but only the legacy content uses it | FIX-BLOCKED (NativeR2 lane: use `StampAlbumTotalHeader`) |
| Scattered collage, deterministic jitter + tilt, tap flies the stamp to the centre (wxml:19-25, 39-42, layout.js) | Adaptive grid; tap pushes the stamp. The legacy content draws the collage when hosted | FIX-BLOCKED (NativeR2 lane) |
| Signed out: 登录后查看自己的册子 + 去登录 (wxml:29) | `objectCards.signIn` + `action.goSignIn` (NativeStampAlbumView.swift:162-174) | SAME |
| 403: 当前身份不能查看 (wxml:29) | `stampAlbum.denied` (NativeStampAlbumView.swift:159-161) | SAME |
| First-page failure: 集邮册无法打开 + 重新载入 (auto-back) (wxml:30) | `stampAlbum.openFailed` + `action.retry` 重试 (NativeStampAlbumView.swift:175-183) | Copy of the button: FIX-BLOCKED (NativeR2 lane: 重新载入). No auto-back: NATIVE-EQUIVALENT (ADA bar: errors keep a retry, nothing leaves on its own) |
| First load: card skeleton ×2 (wxml:31) | `CYSkeleton(.card, label: roam.stamps.loading)` (NativeStampAlbumView.swift:214-217) | SAME |
| Empty: 还没有邮票 + 打开集邮相机 (wxml:32) | `roam.experience.albumEmpty` + `stampAlbum.openCamera` (NativeStampAlbumView.swift:192-202) | SAME |
| (no line under the stamps) | 每投一张换来的那张，就落在这儿。 (`roam.album.mini`, NativeStampAlbumView.swift:205-209) | FIX-BLOCKED (NativeR2 lane: scene-roam album copy, not on the P3 page) |
| Next page: 正在读取下一页; page failure: 这一页没读到 · 点此重试 (wxml:35-37) | `stampAlbum.loadingNext` progress; `StampAlbumContinuationRetry` (NativeStampAlbumView.swift:210-219; CloseW5dPageState.swift:129-136) | SAME |
| Infinite scroll (onReachBottom) | `CYLoadMoreRow` 加载更多 row kept for VoiceOver (NativeStampAlbumView.swift:220-224) | NATIVE-EQUIVALENT (accessible explicit load trigger) |
| Camera FAB `+` when N > 0, aria 打开集邮相机 (wxml:43) | Toolbar camera item 集邮相机 (NativeStampAlbumView.swift:67-74) | NATIVE-EQUIVALENT (toolbar action instead of a floating button) |

## 收集册 · 藏品 (subpackageP3/pages/object-cards/index/index)

App: `App/ObjectCardViews.swift` (`ObjectCardsView`, `ObjectCardDetailView`), `App/ObjectCardPileView.swift`,
`App/ObjectCardsParityViews.swift`, `App/SessionObjectCardsView.swift`; rename sheet `ObjectCardRenameButton` lives in
`App/PlayerGapViews.swift` and `App/MPGap/PlayRoam/ObjectCardCategoryAndRenameSheets.swift` (not this lane).

| MP | App | verdict |
|---|---|---|
| `album-head` + filter chip (category icon + name, `is-on` when not 全部) (wxml:13-16) | Toolbar `Menu` labelled with the MP category icon + name, selected item checked (ObjectCardViews.swift:36-59) | NATIVE-EQUIVALENT (system menu) |
| 分类 sheet: 全部 + 8 categories in a 3-column icon grid (wxml:45-52, index.js:15-22) | Same 9 options with the MP icons in the menu (ObjectCardViews.swift:39-46) | NATIVE-EQUIVALENT |
| ✦ gather / drop, only with more than one card, aria 聚成一团 / 让它们落下来 (wxml:17-18) | `gatherButton` `sparkles`, same labels, `shown.count > 1` (ObjectCardPileView.swift:22, 43-61) | SAME |
| Canvas heap of the latest 40, drag / fling, tap one (wxml:21-24) | `ObjectCardPileView` (40, drag + fling, spring; grid under VoiceOver / Reduce Motion) (ObjectCardViews.swift:110-133) | NATIVE-EQUIVALENT (SwiftUI heap; the grid keeps every card reachable) |
| Signed out: 登录后查看自己的册子 + 去登录 (wxml:27) | `objectCards.signIn` + button read 登录 (`auth.signIn`) | FIX → fixed in bc88a0f2b (`action.goSignIn` 去登录, ObjectCardViews.swift:62-69) |
| 403: 当前身份不能查看 (wxml:27) | `objectCards.denied` (ObjectCardViews.swift:79-82) | SAME |
| First read failed: 藏品册无法打开, auto-back, no retry (wxml:28-29) | `objectCards.openFailed` + 重试 (ObjectCardViews.swift:83-97) | NATIVE-EQUIVALENT (ADA bar: an error keeps a retry; nothing navigates away on its own) |
| Category switch failed: toast 这一类没读到，再点一次试试, old category and pile stay (index.js:167-172) | Same copy (`objects.filterFailed`) as an inline notice above the kept pile, no retry button | NATIVE-EQUIVALENT (persistent, VoiceOver-readable notice; `Tests/AppUITests/ObjectCardFlowTests.swift:35-40` pins it) |
| Loading: card skeleton ×2 (wxml:30) | `CYSkeleton(.card, label: objectCards.loading)` (ObjectCardViews.swift:74-77) | SAME |
| Empty: 还没有收过东西 / 这一类还没收过东西 (wxml:31-33) | `ObjectCardsEmptyTitle` (ObjectCardsParityViews.swift:5-14) | SAME |
| Tap: item flies to the centre with name + place/category; tap it again for the detail (wxml:38-42) | Tap opens the detail (zoom hero from the grid) | NATIVE-EQUIVALENT (one tap to the detail; navigation zoom from the grid) |
| Detail sheet title = card name or 藏品; stage: spin card (drag to turn) / cut-out / photo card (wxml:55-64) | Inline title = name or `objects.item` 藏品; artwork, drag turns frames, adjustable action, plus 上一个角度 / 下一个角度 buttons and `n / N` (ObjectCardViews.swift:181-200, 228-252) | SAME (the angle buttons: NATIVE-EQUIVALENT, VoiceOver / Switch Control access to the turn) |
| 名称 row with edit → 改名 sheet (卡名, 给这张卡起个名字, 64 + count, 保存, server error text); 分类 row (wxml:65-76, 91-99) | `LabeledContent` 名称 + pencil `ObjectCardRenameButton` → rename sheet; 分类 (ObjectCardViews.swift:201-218) | SAME; rename fallback error reads 改名未完成，请重试 where the MP says 改名没成功，请稍后重试 (index.js:472, 482): FIX-BLOCKED (`App/PlayerGapViews.swift`, other lane) |
| 物品信息 · 地点; 3D 生成中 (wxml:77-86) | `objects.information` / `objects.place`; `objects.generating` 3D 生成中 (ObjectCardViews.swift:219-225) | SAME |
| 已改名 toast after rename (index.js:461) | `objects.renamed` toast (ObjectCardViews.swift:206-210, 230) | SAME |

## 通行证 · 钥匙开场 (subpackagePass/reveal/index)

App: `App/PassMembershipViews.swift` (`PassRevealView`, `PassKeyFrames`).

| MP | App | verdict |
|---|---|---|
| Merchant: plain nav + `cy-empty` 商家账号没有通行证 (wxml:3-4) | `ContentUnavailableView("mp.member.merchant", systemImage: "tray")`, standard bar (PassMembershipViews.swift:712-716, 722-724) | NATIVE-EQUIVALENT (system empty state instead of the two-layer art) |
| Full-screen dark stage, overlay nav (wxml:2-3) | `CYNight.ink0` stage, hidden bar background, dark bar scheme (PassMembershipViews.swift:722-724, 748-750) | SAME |
| Key: baked frame sheets, intro 83 f @ 18 fps once then idle 72 f @ 12 fps; Reduce Motion / repeat visit = idle, still frame under Reduce Motion (wxml:6-15, frames.js) | `PassKeyFrames` with the MP sheets (`MPAsset.Other.keyIntro*/keyIdle*`), same counts and rates (PassMembershipViews.swift:600-685, 757-761) | SAME |
| Full version only on first visit per account or after paying (`mode=paid`); Reduce Motion never (index.js:18-27, 75-78) | `pass_reveal_seen_v1` per account key, `full = !reduceMotion && (paid != nil || firstTime)` (PassMembershipViews.swift:693, 838-846) | SAME |
| Timeline: 跳过 at 600 ms until the idle loop; gold gradient 3000, eyebrow 3400, title 3550, line 3750, button 4050 (index.js:13-14, 79-85) | `schedule` / `skipAt` with the same times; 跳过 toolbar item (PassMembershipViews.swift:707-709, 725-733, 846-862) | SAME (跳过 in the bar: NATIVE-EQUIVALENT) |
| Gold wash rising behind the copy (wxml:16) | `goldWash` (`CYNight.passGold0-3`, 0.62 high, slides at step 4; static under Reduce Motion) (PassMembershipViews.swift:794-812) | SAME |
| Copy: 通行证 · 赢取你的钥匙 · 持证期间，主题库里的城市定向随时开玩。 · 开始 (index.js:60) | `mp.reveal.eyebrow`, `mp.reveal.title`, `mp.reveal.line`, `mp.reveal.start` (PassMembershipViews.swift:814-823, 770-772) | SAME |
| Paid copy: 通行证 · 已开通 · {count} 个主题，全部可玩 (else 已开通) · 到 {until} (left out without until) · 进入可玩主题库 (index.js:101-111) | `mp.reveal.eyebrowPaid`, `mp.reveal.titlePaid %lld` / `mp.member.active`, `mp.reveal.linePaid %@` only with `untilText`, `mp.reveal.toLibrary` (PassMembershipViews.swift:814-823) | SAME |
| 开始 / 跳过 → `redirectTo` membership, or the library after paying (index.js:122-130) | `go()` → `.membership` / `.library(kind: .all)`; coming back closes the reveal (redirect semantics); CTA disabled when no destination is bound (PassMembershipViews.swift:741-746, 776-779, 870-876) | SAME |
| Back: navigateBack, else the member tab (index.js:131-134) | System back | NATIVE-EQUIVALENT |

## Summary

| screen | SAME | NATIVE-EQUIVALENT | FIX fixed | FIX blocked |
|---|---|---|---|---|
| 成长中心 | 13 | 9 | 4 | 1 |
| 完整排行榜 | 9 | 2 | 2 | 0 |
| 收集册 · 勋章 (badge wall) | 6 | 12 | 6 | 2 |
| 3D 徽章 | 3 | 2 | 2 | 1 |
| 集邮相机 | 2 | 2 | 5 | 4 |
| 收集册 · 邮票 | 5 | 4 | 0 | 5 |
| 收集册 · 藏品 | 8 | 7 | 1 | 1 |
| 通行证 · 钥匙开场 | 8 | 3 | 0 | 0 |

(Counts are verdicts, not rows: a row with a fixed copy gap and a native rendering note counts in both columns.)

FIX-BLOCKED list (reason):
1. 成长中心 visible 新徽章已点亮 row — MP has it screen-reader-only; `Tests/AppUITests/GrowthBadgeStampParityFlowTests.swift:25-27` pins the visible element (owner decision to switch it to an `AccessibilityNotification.Announcement`).
2. 收集册 `album-intro` opening motion from 我的 — new full-screen motion surface entered from the Account tab (other lane; owner decision).
3. 勋章墙 play-side `badgeCode` scroll + 1.6 s highlight — `test_object_badge_wall_layout.py` forbids `.onAppear` / `.task(` in the wall source; needs an owner-approved scroll hook.
4. 3D 徽章 missing-art state 链接已失效 + 返回 — the MP opens a dead page for an enamel medal without art; owner decision (hide the entry or show the state).
5. 集邮相机 (NativeR2 lane, `NativeStampCaptureView.swift`): camera-denied copy (相机没能启动 / 去设置里开启), the 照片会裁成 4:5… footer, the save-error title + 待确认 wording + 重试 button, and 已入册 + automatic hand-off to the album after 600 ms.
6. 集邮册 (NativeR2 lane, `NativeStampAlbumView.swift`; R/S lane `RoamStampViews.swift`): 我的 / 收到的 tabs, 共 N 枚 vs big N 枚 header, collage + fly, 重新载入 button copy, the 每投一张换来的那张… line.
7. 藏品 rename fallback error copy 改名没成功，请稍后重试 — `App/PlayerGapViews.swift` (other lane).

Checks run (all on this worktree): `Tests/ContractChecks/test_growth_center_index_page_ready.py`, `test_growth_normal_entry.py`,
`test_growth_leaderboard_page_ready.py`, `test_growth_background_scope.py`, `test_growth_preflight_lifecycle.py`,
`test_object_badge_wall_layout.py`, `test_object_badge_wall_page_state.py`, `test_object_badge_3d_preview.py`,
`test_native_presentation_reuse.py`, `test_native_repair_batch_integration.py`, `test_native_ui_accessibility_semantics.py`,
`test_design_system_component_contracts.py`, `test_design_token_unification_contract.py`, `test_native_app_compile_contracts.py`,
`test_w2_04_orders.py`, `tools/check_native_navigation_completion.py` — OK. `test_accessibility_hardening_wave.py` fails 1 test
(`PlayerGapViews.swift` plain pasteboard assignment) on the base too, unrelated to this part. Unit tests added in
`Tests/AppUnitTests/G8JourneyCTests.swift` (not run: no Swift toolchain).

Part status: PARTIAL - all 8 screens compared row by row and every in-lane FIX fixed; 7 groups of FIX-BLOCKED items remain (NativeR2 / other-lane files, UI-test pins, owner decisions).

STATUS: PARTIAL - all 33 in-scope MP screens (roam home in 12 sections) compared row by row: 391 SAME, 177 NATIVE-EQUIVALENT, 91 FIX fixed, 47 FIX-BLOCKED (owner decisions, play/NativeR2 lanes, Core/backend, gates); Swift not compiled here
