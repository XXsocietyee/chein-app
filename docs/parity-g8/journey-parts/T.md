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

PART-STATUS: DONE - all four screens compared row by row; 9 FIX rows fixed, 7 FIX-BLOCKED (tests, Core contract, release gate, owner decisions).
