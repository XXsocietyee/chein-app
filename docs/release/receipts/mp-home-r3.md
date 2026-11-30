# mp-home r3 — Tab 首页 against the mini-program

Branch `mp/r3-home` from `origin/ui/combined-r7`. Brief: `design/handoff-r2:docs/briefs/round3-1127.md` (row `mp-home`), rules from `round2-1127.md`, principles `design-principles.md`.
MP source: `origin/mp-source:chengyinhub-xcx` (snapshot of hengyin master 2026-11-24). Pages read: `pages/index/index.{wxml,js}`, `utils/index/{home-action-banner,feed-card}.js`, `pages/activity/list/index.wxml`, `subpackageMember/components/cy/scene-play-activity-detail/index.wxml` (what `pages/activity/detail` hosts), `pages/topic/index/index.wxml`.

Gates (last run on the tip, r3 continue): `tools/generate_project.py` OK · `tools/check_scaffold.py` PASS · `tools/check_a11y_lint.py` PASS (0 new) · `tools/check_typography_lint.py` PASS · `tools/contract_ratchet.py --check` new 0 (re-arm run: the one new raw-colour hit, the avatar ring `Color(.systemBackground)`, fixed to `.background`). No Swift compiler here: edits mirror existing patterns; nothing deployed. Merchant features and the story-flow theme untouched.

Strings: `docs/port/strings/mp-home-r3.json` (6 keys; r3 continue added `activity.meetingPoint.openMaps`, `activity.hero.when %@`, en + zh-Hans) merged into `Resources/Localizable.xcstrings`: `homeFeed.type.orienteering` 城市定向 / City orienteering, `homeFeed.type.freeExplore` 自由探索 / Free exploration, `homeFeed.startingSoon` 即将开始 / Starting soon, `homeFeed.loadingMore` 正在加载更多 / Loading more…. (`homeIndex.logo` from the re-arm was removed again in round 3 continue — the logo bar item is gone.)

## MP sections top-to-bottom vs native

### `pages/index/index` → `App/HomeFeedView.swift` (+ `HomeHeroHeaderSectionView` in `App/HomeSearchTabParityViews.swift`)

MP order: `sec-hero` (action-banner swiper, logo, greeting, 玩家 · 城市, avatar) → `v3-locprompt` → `sec-reco` 编辑精选 → `sec-nearby` 附近活动 → `sec-upcoming` 即将上线 → `sec-feed` 主题 / 活动.

| # | Difference | Status |
|---|---|---|
| 1 | Action banners were folded into a "More ways to play" menu; MP shows them as the hero swiper. | **Fixed** — paging poster shelf (`ScrollView` + `.scrollTargetBehavior(.paging)`, poster + `.headline` title, one tap opens the route), `homeIndex.actionBanner.<id>` ids kept. Owner-Q9 extra items (templates, project editor) stay in the menu, shown only when present. |
| 2 | Banner order was 成为俱乐部 → 成为商家 → 和朋友报名活动; MP 1121 N1 is 和朋友报名活动 → 成为俱乐部 → 成为商家. | **Fixed** in `Core/HomeSearchTabParity.swift` `fixedActionBanners`; 3 Swift tests updated to the MP order (`HomeSearchTabParityTests`, `PlayerReleaseGateTests`, `ProfileParticipantValidationAppTests`). Release still hides 成为商家 (`playerActionBanners`). |
| 3 | 继续游戏 / 继续探索 continuation section sat between the hero and the location card; not on the MP home. | **Fixed** — not rendered on 首页 (host still loads it; `PlayContinuationBannerView` kept for other callers/tests). |
| 4 | Discovery banner shelf (`/banner` read) between 附近活动 and 即将上线; MP: "固定行动 Banner 不再请求后台随机图". | **Fixed** (section removed). **Re-arm:** `HomeFeedModel.loadMissing` no longer reads `/banner` or the category list on resume/refresh (MP `index.js` reads neither); `schedule(.banners/.categories)` / `loadBanners` / `loadCategories` stay for explicit callers. Unit tests edited to match (see re-arm section). |
| 5 | Today card + pass-store card after the infinite stream; neither is on the MP home. | **Fixed** — removed from 首页. `MotionTourTests.testTour1…` starts at the rails now (Today step removed). Widget publishing of the next ticket in the host is unchanged. |
| 6 | Location consent card came after continuation; MP puts it right under the hero. | **Fixed** (follows from 3). |
| 7 | 我的地盘 city rail under 编辑精选 — not in MP. | **Kept** — explicit owner request (round-1 Q1, City Monopoly). |
| 8 | 编辑精选 capped at 12; MP `_buildRecoHero` shows 5. | **Fixed** (`prefix(5)`; the read already asks for 5). |
| 9 | 编辑精选 meta was date · place · price; MP `metaLine` = 「N 人已报名」 · time, else the place; no price. | **Fixed** — `railMeta`; `TopicSummary.signupCount` decoded (`signupCount‖enrollCount‖joinCount‖signUpCount`), shown with the existing `activity.pinned.going %lld` (zh 「%lld 人已报名」). MP's 🔥 emoji dropped (calm surface, P7). |
| 10 | 编辑精选 facts drawn twice (featured-facts block + a caption line), up to 4 lines, two categories. | **Fixed** — one club line + one tag row (Beta 试玩 · first category · status, MP `v3-reco-tags`); caption line removed; `featuredCategoryTags` = first category only. |
| 11 | 附近活动 meta was date · place · price; MP = time (or 进行中) · distance. | **Fixed** — `ActivitySummary.distanceMeters` decoded from `distance` (m), formatted with `Measurement…formatted(.measurement(width: .abbreviated, usage: .road))` (km in zh-Hans, miles in en-US); live rows show the 进行中 chip instead of the time. |
| 12 | 即将上线 meta was date · place · price; MP = `addressName ‖ formattedDateTime`, then countdown, fallback 即将开始. | **Fixed** — place else time; `homeFeed.startingSoon` when no start date. |
| 13 | Rail VoiceOver labels spoke the price the rails no longer show. | **Fixed** — rails speak name + their meta line (+ featured facts on 编辑精选); stream cards keep price/time/place. |
| 14 | Stream eyebrow said 主题 / 活动 (repeats the segmented picker); MP `feedTypeLabel` = 城市定向 (productType 1) / 自由探索 (2) / none. | **Fixed**. |
| 15 | Load-more sentinel was a bare spinner; MP `loading-more` 正在加载更多 (P10). | **Fixed** — `ProgressView("homeFeed.loadingMore")`; first-page load keeps 正在加载…. |
| 16 | 首页 search field + map button in the bar; MP home has no search. | **Not changed** — owner Q9 / P18 search lane (`design/r3-search`) owns it. |
| 17 | Empty / error / no-more states (暂时没有主题/活动, per-rail 加载失败 + 重试, · 没有更多了 ·, 正在更新…). | Already matched; no change. |

### `pages/activity/list/index` (banner 和朋友报名活动) → `App/OfficialEventsBrowserView.swift` / `OfficialEventCard`

| Difference | Status |
|---|---|
| Card meta order was city → countdown → participants; MP `oe-meta` = time · city · N 人参与. | **Fixed** (`App/OfficialEventComponents.swift`). |
| Search → chip tabs → summary row → list; 我发布的 / 邀约 links in the toolbar (no WeChat capsule). | Matches (toolbar placement is the prior documented native choice). |
| 首页 opened the list as a sheet (with 关闭); MP `navigateTo('/pages/activity/list/index')` is a page. | **Fixed (r3 continue, OWNER RULE 2)** — `App/SessionHomeFeedView.swift`: `.navigationDestination(isPresented: $showsOfficialEvents)` pushes it onto the 首页 stack (inline title, system back, no 关闭), same as the reviewed-page route; banner and 更多玩法 entry both push. `.id(officialEventReader.scope)` and the scope reset kept. |
| MP shows 邀约 only when not loading/failed; native always shows it. | **Fixed (continue 3)** — `App/OfficialEventsBrowserView.swift`: `listLoaded` set by the loaded list's `onAppear` / cleared on `onDisappear` (MP list/index.wxml:27 `!loading && !curError`); the toolbar 邀约 link shows only then. UI test `testGuestCanBrowseButPrivateInboxRequiresLogin` waits for the list first, unchanged. |

### `pages/activity/detail` → `scene-play-activity-detail` → `App/ActivityDetailView.swift`

MP order: hero (status, title, date) → cancelled notice → facts (分类 / 集合点 / 已报名 / 主题路线) → 关于这场活动 → 主理人 → N 人已报名 → 关联玩法模板 → 票种 → 评价 → bar.

| Difference | Status |
|---|---|
| Cancelled notice came after the info card and action rows. | **Fixed** — right under the hero; contract pin in `test_activity_registration_parity_w2_06.py` updated with a one-line reason. |
| 主题路线 was a separate section after the map. | **Fixed** — directly after the facts. |
| 关联玩法模板 hidden behind "More info". | **Fixed** — between people and 票种 (also on the city-event variant). |
| Static map section (not in MP; MP 集合点 row opens the map). | **Fixed (r3 continue)** — removed from both variants; the 集合点 fact row is a `Button` that opens Maps when coordinates exist (MP `openLocation`, hint `activity.meetingPoint.openMaps` 导航到集合点 / Opens directions to the meeting point in Maps). |
| Native info card + action rows (directions / review / channel) above the facts. | **Fixed (r3 continue)** — `E1ActivityInfoCard` and `ActivityActionRows` removed from the page (the card repeated 分类 / 集合点 / 已报名 with duplicate ids; date lives in the hero, price in 票种); 写评价 stays with the reviews; the in-game channel row (native extra, joined players only) moved after the MP sections. |
| City-event variant (`App/NativeR2/CityOrientation/CityOrientationEventDetailList.swift`, behind `NativeR2Flags.cityOrientation`): map section; people / plays / reviews mounted after 票种 via `more()`. | **Fixed (r3 continue)** — map removed, 集合点 row opens Maps; new `people` / `reviews` slots put 主理人 · N 人已报名 · 关联玩法模板 between 关于 and 票种 and 评价 right after 票种; channel after the MP sections. |

| Hero (`E1ActivityHero`, `App/E1ActivityDetailParts.swift`): status + price chips, title, starts-in, place; MP `activity-hero` = status badge, title, 「活动时间 · start - end」. | **Fixed (r3 continue)** — price chip removed (price is in 票种 / the footer), place line replaced by the MP date line (`activity.hero.when %@` 活动时间 · %@ / %@, id `activity.detail.when`); the place is the 集合点 fact right under the hero. Live starts-in line kept (optimization). Date helper extracted to `E1ActivityWhen`. |

Contract pins updated with one-line reasons (r3 continue): `test_activity_registration_parity_w2_06.py` (fold order without the info card/map; meta has exactly one Button = MP `openLocation`), `test_activity_design_structure.py` (facts instead of the map in the order; no map / info card in the fold), `test_accessibility_hardening_wave.py` (no embedded map; meeting-point hint), `test_activity_reviews.py` (city list: people < 票种 < reviews < more, no map).

### `pages/topic/index/index` (编辑精选 / 主题 target) → `App/TopicDetailView.swift`

MP 详情: name + subtitle → 参与商家 → 开局前准备 (joined) → 节点介绍 → 活动内容 → 出发前 → 场次 (explore) → 参与品牌 → 组队 → 评价. MP 故事: 人物 → 章节/护照 → 主要角色.

| Difference | Status |
|---|---|
| 开局前准备 sat after 组队. | **Fixed** — after 参与商家, before 节点介绍. |
| Venue/address card in 详情; MP owner V-22b removed it. | **Fixed** (removed). |
| 人物 cast row was in 详情. | **Fixed** — leads 故事 (above 章节). The 故事 tab anchor stays on 章节 (`.id(TopicXcxTab.nodes.anchor)` is pinned). |
| 主要角色 (G6 characters) was mid-详情. | **Fixed** — closes 故事, before 路线. |
| Owner rows (转为正式主题 / 移交给俱乐部承接) mid-page; MP has them under the hero / in the Beta block. | **Fixed (re-arm, exact MP placement)** — inside the hero section above the stat bar and tabs: 移交给俱乐部承接 right after the hero (MP `topic-transfer-entry`, index.wxml:126), 转为正式主题 inside the Beta block under the badge (index.wxml:138); both `.bordered` `.small`. The separate 主题运维与快捷资料 section is gone; ids `topic.transferClub.open` / `topic.graduateBeta.open` kept. |
| 我的游玩记录 row, topic.availability section, audio guide. | **Kept** — MP has these as popups/hero CTA; no order conflict worth the risk. |

## Re-arm (coordinator visual check 13:34 UTC, build 86d15ee7b, `d2-home`, zh-Hans)

Merged `origin/ui/combined-r7` (clean). MP `pages/index/index.wxml` `sec-hero`: "Banner 顶到页面顶部，头像浮层，白点在图最底部".

| Coordinator finding | MP | Native now (`App/HomeSearchTabParityViews.swift` `HomeHeroHeaderSectionView`, `App/HomeFeedView.swift`) |
|---|---|---|
| Large title 首页 + greeting row above the banner | banner first; no title row; logo top-leading (`v3-home-logo`) | **Fixed** — with the hero, the bar is inline + transparent (`toolbarBackground(.hidden)`, `.toolbarColorScheme(.dark)`), title hidden (principal placeholder; `appNavigationTitle("homeFeed.title")` kept for back labels), MP logo mark top-leading (`homeIndex.hero.logo`, new key `homeIndex.logo` 城瘾 / Chein). Without the hero (guest fixtures, offline) the tab keeps `.large`. |
| Banner inset, rounded, no dots | full-width swiper from the top edge, `heroBannerH` 480 → 60% viewport, black stage, poster aspectFit 68% wide from 23%, title centred above the dots, top/bottom scrim, `autoplay` 5.5 s unless reduced motion | **Fixed** — List runs under the bar (`ignoresSafeArea(.container, edges: .top)` + `contentMargins(.top, 0)`, hero only); edge-to-edge 480 pt paging `ScrollView` (`scrollPosition(id:)`), black stage, poster `scaledToFit` 68% wide, MP `v3-hero-fade--action` gradient stops, white title, page dots (current = 16 pt bar) 32 pt from the bottom; autoplay every 5.5 s, off with Reduce Motion or VoiceOver. `homeIndex.actionBanner.<id>` / `.carousel` ids kept. |
| Avatar not over the banner | `v3-avatar` floats over the image, opens 我的 (`goUser`) | **Fixed** — 56 pt avatar with a background-colour ring floats on the banner's bottom-trailing edge (half over the image), same `homeIndex.hero.avatar` button → 我的. |
| Greeting row placement | `v3-hero-greet-row`: name line (display, bold), then `✓ 玩家 · 城市`; guests still get the city row | **Fixed** — directly under the banner (coordinator: "greeting row under it"); name `.title2.bold` header, then 玩家 · city menu; guests keep the city row; trailing room reserved for the floating avatar (MP `heroActionsReserve`). Native note: the MP overlays this row on the image top; under-the-banner keeps it legible on any poster. |
| City reads "Shanghai" in zh-Hans | `· {{city}}` (Chinese) | **Fixed** — `cityText` maps English names back to 上海/北京/杭州/深圳/广州/成都/全国/选择城市 in zh, and `CoreLoopCopy.tr` keeps 上海 → Shanghai in en (host may pass a roam-area label in either spelling). Fixture `d2-home` now passes 上海 like the API. |
| 即将上线 and feed tabs present in MP order | reco → nearby → upcoming → feed | Checked: `feedSection(.recommended)`, (我的地盘 owner rail), `.nearby`, `.upcoming`, `streamSection` — unchanged order. |

Test files edited for MP-driven changes (no compiler here): `Tests/AppUnitTests/HomeFeedReturnModelTests.swift` (resume/refresh read `/banner` 0 times; readiness stays `.loading` until an explicit `loadBanners`/`loadCategories`), `Tests/AppUnitTests/NormalHomeRuntimeRecoveryTests.swift` (offline home records only the page failure). `ProfileParticipantValidationAppTests` hero init unchanged (same parameters).

Gates on the tip: see the line at the top.

## Round 3 continue — OWNER RULE 2 (11-27 ~14:25): native navigation, one design system

Merged `origin/ui/combined-r7` (fast-forward). The re-arm's transparent-bar treatment is MP nav chrome, which OWNER RULE 2 forbids ("Lanes that moved a banner under a transparent nav bar must restore the standard large title").

| Re-arm change | Now |
|---|---|
| Inline transparent bar over the banner (`HomeFeedHeroChrome`: `.inline`, `toolbarBackground(.hidden)`, `.toolbarColorScheme(.dark)`, hidden principal title, MP logo item) | **Reverted** — `App/HomeFeedView.swift`: `.appNavigationTitle("homeFeed.title")` + `.navigationBarTitleDisplayMode(.large)` on every state; large top-left 首页. Logo toolbar item and `homeIndex.logo` key removed. |
| List under the status bar (`HomeFeedHeroEdge`: `ignoresSafeArea(.top)`, `contentMargins(.top, 0)`) | **Reverted** — the List keeps the system safe area under the large title. |
| 480 pt black edge-to-edge stage, top/bottom `LinearGradient` scrim, white title over the art, white dots | **Replaced** — `HomeActionBannerSlide`: 4:3 rounded card (`CYRadius.card`, continuous) inset by `CYSpacing.pageHorizontal`, poster `scaledToFit` on the dark stage, title under it in `.headline`; no gradient. Dots under the shelf in hierarchical styles (`.primary` / `.quaternary`). Paging, `scrollPosition(id:)`, 5.5 s autoplay (off with Reduce Motion / VoiceOver) and ids `homeIndex.actionBanner.<id>` / `.carousel` kept. |
| 56 pt avatar with a ring floating half over the banner (`offset`) | **Replaced** — 48 pt avatar trailing the greeting row (same `homeIndex.hero.avatar` button → 我的). |
| Greeting `.title2.bold` | `.title3.bold` — one step under the large title. |

MP content order under the title is unchanged: banner → greeting / 玩家 · city → location card → 编辑精选 → (我的地盘 owner rail) → 附近活动 → 即将上线 → 主题 / 活动 feed.

### `d2-home` fixture = exactly the MP 首页 content (r3 continue)

`App/HomeFeedFixtureSupport.swift` `HomeFeedFixtureHostView`: no continuation card (`fx-continue` removed), no Today seeding (`--design-today` plumbing and `HomeTodayFixtures.activityEvent` removed; `ticket` / `clubEvent` stay for the Today-card previews and wave fixtures), and the reader no longer serves synthetic `/banner` items to the hero fixture. `Tests/AppUITests/MotionTourTests.swift` tour 1 launches `d2-home` without `--design-today`.

## Round 3 continue (2) — 15:09 coordinator note, P21 mini bar, re-scan

Merged `origin/ui/combined-r7` (clean). Gates on `7946bc762`+: `generate_project.py` OK · `check_scaffold.py` PASS · `check_a11y_lint.py` PASS (0 new) · `check_design_consistency.py` PASS · `contract_ratchet.py --check` 52 failing / baseline 52 / **new 0**. No compiler: Swift mirrors existing patterns (`if #available(iOS 18, *), flag` as in `MotionR2Rewards`).

| MP page → native | Difference | Status |
|---|---|---|
| `pages/index/index.wxml:44` `v3-hero-mem` → `App/HomeSearchTabParityViews.swift` greeting row | Coordinator 15:09: a checkbox glyph next to 玩家. MP = a filled `--cy-color-rare` member badge + 玩家 (secondary text); role badges elsewhere are `subpackageMember/components/roleBadge` (玩家 / CLUB / 商家 / 官方 word chips). | **Fixed** — the design-system role/status label `CYStatusChip("homeFeed.player", tone: .rare, systemImage: "person.fill")` (indigo = rare; merchant viewer: `account.role.merchant`, `.info`, `storefront.fill`), id `homeIndex.hero.role`. The 16 pt MP bitmap and the en-only `person.crop.circle.badge.checkmark` are gone; the row (role + city) is one `.footnote` size. |
| `pages/activity/list/index` push (`App/SessionHomeFeedView.swift`) | The merge left two `navigationDestination(isPresented: $showsOfficialEvents)` (mine + mp-nav's). | **Fixed** — kept mp-nav's (with `.cyPushedChrome()`); one destination per binding. |
| 成为俱乐部 (`/pages/club/apply/index`) | Previous Not-done row (sheet). | **Done by mp-nav r3** — now `navigationDestination(isPresented: $showsClubApplication)` push. Row closed. |

### P21 — running activity mini bar (all tabs)

Files: new `App/ActiveSessionMiniBar.swift`; `App/QuestLiveActivityCenter.swift` (feeds the store from `show` / `redecoratePlay` / `end`, `toggleRun(kind:pause:)` = the Live Activity button path, `setPlayContext` / `clearPlayContext` mark the play screen on/off screen); `App/RoamLiveSessionView.swift` (extra `.onAppear` / `.onDisappear` lines mark the roam screen visible; pinned lines untouched); `App/PlayExperienceView.swift` (`.modifier(ActiveSessionPlayHostMarker())`); `App/QuestifyApp.swift` (`.modifier(activeSessionBar)` on each of the five tab roots, both iOS 18 `Tab` and iOS 17 `tabItem` paths).

- **State:** `ActiveSessionStore` (`@Observable`, MainActor) holds the roam / play entries exactly as last published to the Live Activity (P5: bar, HUD, island and Lock Screen are one object). Recorded before the ActivityKit authorization check, so the bar works with Live Activities off. Story audio and event countdowns are not runs and stay out.
- **Bar** (`safeAreaInset(.bottom)` above the system tab bar, material card, `CYRadius.card`): tinted icon tile (walk / flag), title (session title, else 漫游中 / 游戏进行中), one live value — `Text(timerInterval:)` while running (ticks by itself, P2), `已暂停 · mm:ss` when paused, else next-stop distance — and one control: pause / resume (`playx.run.pause` / `.resume`, 44 pt). Hidden when the tab bar is hidden or the run's own screen is up.
- **Expanded HUD** (`fullScreenCover`): roam → its own `RoamLiveSessionView` with the shared `makeRoamLiveSessionController()` (`roamLiveDestination`), games / city run → `ActiveSessionPlayHUD`: title, clock as hero (P1), the existing `PlayHUDNextStopCard` (下一站 · distance · 线索), one `.borderedProminent` pause/resume (P3). 收起 (chevron.down) top-leading.
- **Motion spec:** tap on the bar → the bar zooms into the full-screen HUD (`matchedTransitionSource(id: "activeSession.miniBar")` on the bar + `.navigationTransition(.zoom(sourceID:in:))` on the cover; the bar keeps identity as the zoom source) → tab bar, tab content and its large title stay fixed underneath → system zoom timing; bar in/out `.smooth` opacity, no custom curves → swipe down (system interactive zoom dismiss; plus a downward drag on the play HUD for iOS 17) or 收起 zooms back into the bar → **Reduce Motion:** no zoom, the cover is presented without animation and its content crossfades in (0.2 s opacity); bar appears without animation.
- Strings (en + zh-Hans, `docs/port/strings/mp-home-r3.json` + catalog): `activeSession.roam.title` 漫游中 / Roaming, `activeSession.play.title` 游戏进行中 / Game in progress, `activeSession.expand.hint` 展开实时面板 / Opens the live view, `activeSession.collapse` 收起 / Collapse.
- Known limit: leaving `RoamLiveSessionView` pauses the walk (`owner.pause()` in its pinned `onDisappear`, roam lane's behaviour), so a roam usually shows in the bar as 已暂停 with 继续; collapsing the roam HUD pauses it the same way. `PlayExperienceView` keeps the tab bar, so it carries `ActiveSessionPlayHostMarker` (own flag, separate from the map views' `setPlayContext` flag) and the bar hides while the game host is up.

### Re-scan of 首页-reachable pages (continue 2)
- `HomeFeedView`, `HomeSearchTabParityViews`, `SessionHomeFeedView`, `OfficialEvents*`, `ActivityDetailView`, `E1ActivityDetailParts`, `TopicDetailView`: no `.font(.system(size:))`, `.tracking`/`.kerning`, `Color(red:)` or transparent-bar chrome; the only `LinearGradient` is the activity hero's legibility scrim over the cover photo (functional, kept). `.cyText` uses are the shared CY wrapper.
- MP 首页 order under the large title re-checked: banner → greeting / 玩家 · city → location card → 编辑精选 → (我的地盘 owner rail) → 附近活动 → 即将上线 → feed — unchanged.

## Round 3 continue (3) — 16:37 / 16:53 coordinator sweeps

Merged `origin/ui/combined-r7` (fast-forward). No compiler/simulator here: edits mirror existing patterns. Gates: generate_project OK · check_scaffold PASS · a11y lint 0 new · design consistency PASS · contract ratchet 52 / baseline 52, new 0 (`test_global_search_category_recovery` file pin re-pinned with a one-line reason).

| Finding | Cause | Status |
|---|---|---|
| 16:53 `d2-home`: 4 s after launch the page is still dimmed under a grey overlay with a logo watermark; 编辑精选 / 附近活动 show 正在加载… | The grey + logo is the system launch screen (`Config/Info.plist` `UILaunchScreen` = `LaunchBackground` + `LaunchMark`). `AppSessionContainer` skipped the production session only for the App Store screenshot flag and a list of older fixture flags — **`--design-fixture` was not on it**, so every design-fixture launch first built the full `AppSession` (account restore, network clients) although the fixture root never shows it; the first frame came late and the screenshot caught the launch-screen fade over the first (loading) frame. The P21 mini bar is not mounted on fixture roots (only on the five session tab roots) and the sheet backdrop (`NativeR2SheetBackdrop`) is only on while a `cySheet` is presented — neither can dim a tab root. | **Fixed** — `App/QuestifyApp.swift`: `--design-fixture <id>` (same value rule as `fixtureArgument`) returns `session = nil` before any composition is built (not when a composition is injected, so unit tests are unchanged); `FixtureThemeDomainModifier` keeps its old input (`!isDesignFixture`), so fixture theming is unchanged. The fixture reader answers synchronously, so the rails replace 正在加载… on the first pass. Needs a simulator pass to confirm the first frame time. |
| 16:37 / 16:53 `d2-search`: 类别 card renders as one tall narrow pill with an icon | Category capsule = `Label` in a `.bordered` capsule inside `TemplateChipFlow`; nothing pinned the label style or its width, so the row could collapse to the icon / a wrapped name. | **Fixed** — `App/GlobalSearchView.swift`: the capsule label is `.labelStyle(.titleAndIcon)`, `.lineLimit(1)`, `.fixedSize()` (icon + name on one line at natural width; the flow wraps whole capsules). Simulator check still needed. |
| 16:37 `d2-search`: 推荐搜索 chips are Chinese in the English UI | `GlobalSearchRecommendedKeywords.china` are China-market search terms (they query Chinese content; the US market gets none via `keywords(for:)`). | **Not changed** — market data, not app copy (brief: "if they are server data, fine"). |

## Round 3 continue (4) — hourly re-scan

Merged `origin/ui/combined-r7` (fast-forward). Sweep `docs/sweeps/latest/mp-home/sheet-zh-Hans.jpg` (build 070117595) shows only the launch logo — coordinator 17:40 note: taken under archive load, not a regression; no launch-code change made from it. Gates on `3c349eef2`: generate_project OK · check_scaffold PASS · a11y lint 0 new · design consistency PASS · contract ratchet 52 / baseline 52, new 0 (the new `@AppStorage` key is catalogued in `docs/ops-safety/client-data-catalog.json`).

| MP page → native | MP sections | Difference | Status |
|---|---|---|---|
| `pages/index/index.wxml:44-63` city `cy-dropdown range="{{manualCityOptions}}"` → `App/HomeSearchTabParityViews.swift` `cityControl` | 20 cities `utils/index/home-city-location.js` CITY_OPTIONS (北京 … 合肥), no 全国 | Native menu = 全国 + 6 cities; its 全国 item was a dead tap (`selectHomeCity` returns on nationwide). | **Fixed** — menu lists the 20 MP cities in MP order (`HomeHeroCityNames.manualOptions`, 市 suffix dropped like the located label); 全国 item removed; English names for all 20 (`HomeHeroCityNames.english`, also accepts 北京市 spelling). Core `defaultSupportedCities` untouched. |
| `onManualCityChange` → `homeCity.saveLastCity` → `App/SessionHomeFeedView.swift` | city survives relaunch | Native kept the pick in `@State` only. | **Fixed** — `@AppStorage("homeIndex.manualCity")`; still a local label, never `session.roamArea`. Pin in `test_fix_r8_mp_first_pc.py` updated with a one-line reason. |
| `onTapHomeCity` (re-locate when the city came from location) | tap → `getHomeCityLocation({userInitiated})` | Native has no foreground city reverse-geocode path on 首页. | ~~Not done~~ **Fixed in continue 32** (city menu 使用当前位置, located on the device). |
| `v3-locprompt` → `App/HomeCityLocationConsentCard.swift` | title 首页城市定位 · body · 暂不定位 / 同意定位 | — | ✓ matches (GroupBox, `.bordered` / `.borderedProminent`, `ViewThatFits`). |
| `pages/search2/index` → `App/GlobalSearchView.swift` | field + 筛选 → 搜索历史 (清空) → 推荐搜索 → 类别 (loading / failed / hidden when none) → 在地图上找; 筛选 sheet 日期 / 价格 / 排序 / 重置 · 搜索 | — (submit button shown only with a keyword is the documented d2 choice) | ✓ order, copy (搜索历史 / 清空 / 推荐搜索 / 类别 / 在地图上找) and states match; swipe-to-delete a history row is the P18 addition. |
| `pages/search2/result` → same view, results branch | scope tabs → skeleton / 没能完成搜索 + 重试 / 没有找到 / 重试本页 → list → 没有更多了 · 重新搜索 | — | ✓ (`globalSearch.failed`, `globalSearch.empty`, `searchMap.retryPage`, `searchMap.endOfResults`, `searchMap.refreshResults`). |
| `pages/activity/official-*` | — | Owned and done by mp-activity (`mp-activity-r3.md` rows 13–16). | Skipped (other lane). |

## Round 3 continue (5) — 18:06 sweep (build 070117595), `rep3-activity-detail` zh-Hans + en

Screenshot: `docs/sweeps/latest/mp-home/zh-Hans-rep3-activity-detail.jpg`, `en-rep3-activity-detail.jpg`. MP: `subpackageMember/components/cy/scene-play-activity-detail/index.{wxml,js}` (hero, footer `activity-action` wxml:144-150).

| MP page → native | Difference seen | Status |
|---|---|---|
| hero `activity-hero` → `App/E1ActivityDetailParts.swift` `E1ActivityHero` + `App/NativeR2/Explore/ExploreDesignPass.swift` `ExploreStartsInLine` | An ended activity (11月21日) read 「进行中 · 还剩 已结束」 / "In progress · Ends in Ended": `TimelineView(.explicit)` with only past dates hands back a past `context.date`, so the line took the start as now. | **Fixed** — the line uses `max(context.date, Date())`; an ended activity shows no live line (status 已结束 + 活动时间 only, as MP). Also fixes the same stale line on 首页 rails. |
| hero status badge | 已结束 (neutral = `.secondary`) rendered dark grey on the black scrim — unreadable. | **Fixed** — the hero text stack resolves in `.colorScheme(.dark)` (scrim is always black), so neutral reads light grey; tones unchanged. |
| footer `activity-action` → `App/ActivityDetailView.swift` `registrationAction` | 「¥58.00 起 · 24 人已报名」 and the going stack 「24 人已报名」 said the count twice. MP footer = share + one main button. | **Fixed** — the summary line drops the count when the going stack (P6) shows it; price stays. |
| `pages/index/index` offline (per-rail `cy-error` 加载失败 + 重试, feed error) → `d2-home-offline` (`App/DesignFixtures/D2Fixtures.swift`, `App/HomeFeedFixtureSupport.swift`) | Sweep `zh-Hans-d2-home-offline.jpg`: whole page 「首页暂不可用 · 这项功能还没开通」 — the fixture passed `auth.notConfigured` (feature-off), not an offline state. | **Fixed** — new fixture scenario `offline` throws `URLError(.notConnectedToInternet)` from every rail and the feed page, so the shot shows the real MP failure states (per-rail 加载失败 + 重试, feed error). App code unchanged. |
| `pages/search2/result` → `d2-search-results` (`App/DesignFixtures/D2Fixtures.swift`) | Sweep `zh-Hans-d2-search-results.jpg` is identical to the empty search page — the fixture never ran a search, so the result list (scope tabs → rows → 没有更多了) was never shot. | **Fixed** — fixture passes `initialQuery: GlobalSearchQuery(keyword: "Lantern")` (the MP link-keyword path), so the page searches once on appear. App code unchanged. |
| footer main button 「—」 | MP `actionFor`: `isSignUp` not 0/1 → `{state:'unavailable', text:'—'}` disabled. | ✓ matches MP (fixture has no `isSignUp`). |

## Round 3 continue (6) — 18:54 sweep (build 1300a48db), mp-home sheets zh-Hans + en

Build 1300a48db predates `56f6f8aaf` (d2-home-offline) and `67f829a46` (d2-search-results), so those two tiles still show the old feature-off / empty-search shots; recheck next sweep. Merged `origin/ui/combined-r7` into `mp/r3-home` first (clean).

| MP page → native | Difference seen (screenshot) | Status |
|---|---|---|
| `scene-play-activity-detail/index.wxml:147-153` footer → `App/ActivityDetailView.swift` `registrationAction` | `zh-Hans-rep3-activity-detail.jpg` / `en-…`: footer still stacked 「¥58.00 起」 + avatar 「24 人已报名」 above the button; the count is already in the 已报名 fact row and the 「N 人已报名」 people section (3×). MP footer = share + one main button. | **Fixed** — footer is the one main button only (share stays in the toolbar). `pinnedSummary` kept for the city-event variant's 价格 fact row. |
| `index.wxml:41-43` section title 关于这场活动 → `Section("activity.about")` | zh read 活动介绍. | **Fixed** — zh-Hans `关于这场活动` (en stays "About this activity"). |
| `wave-today-club` (`App/DesignFixtures/WaveFixtures.swift`) | Bare `HomeTodayCard` + "Synthetic tap × 2" debug line. | **Not changed** — motion-only fixture; the Today card is not on the MP home and is not rendered on 首页 (row 5). |
| `d2-home` | 首页 large title, banner + dots, greeting 玩家 · 上海, 编辑精选 footnote and first card. | ✓ matches the 15:09 check. |

## Round 3 continue (7) — 19:50 coordinator sweep (build 3568fe51b), mp-home sheets zh-Hans + en

Screenshots: `docs/sweeps/latest/mp-home/sheet-en.jpg`, `sheet-zh-Hans.jpg`, `en-rep3-activity-detail.jpg`. Build 3568fe51b predates `bf305d1ba` (footer summary line removed), so the price/going line above the button is already gone on this branch. Merged `origin/ui/combined-r7` first (clean).

| MP page → native | Difference seen (screenshot) | Status |
|---|---|---|
| `scene-play-activity-detail/index.js:78-79` `actionFor` 「—」 → `App/ActivityDetailView.swift` footer | `en-rep3-activity-detail.jpg`: empty grey capsule with "—" (fixture has no `isSignUp`). The MP 「—」 is not an action (`ActivityPrimaryAction.isPlaceholder`). | **Fixed** — `showsFooter(detail)`: keeps the `registrationEnabled` gate, hides the bar for `.unavailable` unless the host footer (取消活动并退款) applies; content margin follows. Pin in `test_activity_design_structure.py` updated with a one-line reason. |
| `index.wxml:13-14` `activity-hero__fallback` → `App/E1ActivityDetailParts.swift` `E1ActivityHero` | Hero = generated "DEBUG ART" gradient + leaf glyph. MP: no image → plain subtle surface under the scrim. | **Fixed** — no safe URL → `palette.bgSurfaceSubtle`; a real cover uses `E1CoverArt` without the debug label/glyph. |
| `rep3-activity-detail` fixture (`App/ActivityFixtureSupport.swift` reviews scenario) | zh UI showed Lantern Market Quest (fixture) / Lantern Square / Walk · Food. | **Fixed** — title, place, description, categories and ticket names follow the UI language. |
| `pages/search2/result/index.wxml:31-32, 67-69` cover fallback → `App/SearchMapComponents.swift` `SearchMapCard` | `d2-search-results`: grey block with a generic stack glyph. MP fallback = the result kind icon on the subtle surface. | **Fixed** — `coverImage`: `AsyncImage` of the safe URL, else `bgSurfaceSubtle` + the kind symbol in `.secondary`, `CYRadius.md` corners. |
| `d2-search` 推荐搜索 (`App/SearchMapFixtureSupport.swift`, `App/DesignFixtures/D2Fixtures.swift`) | 骑行 / 城市 / 外滩 … in the English UI. | **Fixed** — fixtures use `GlobalSearchRecommendedKeywords.fixtureKeywords` (zh = MP China list, en = the same eight terms in English). Production market logic unchanged. |
| `d2-home` fixture (`App/HomeFeedFixtureSupport.swift`) | zh: 编辑精选 card "Sample neighborhood route", banners/category English. | **Fixed** — `HomeFixtureLanguage`: topic, activity, banner titles, category and Today candidates follow the UI language. |
| `wave-today-club` (`App/DesignFixtures/WaveFixtures.swift`) | Debug line "Synthetic tap × N". | **Fixed** — line and counter removed; the synthetic tap loop stays. |

## Round 3 continue (8) — 20:11 sweep (build a250afd77), mp-home sheets zh-Hans + en

Merged `origin/ui/combined-r7` first (clean). Build a250afd77 predates `66c41fe9e` (continue 7: dead 「—」 footer hidden, plain hero, kind-icon covers, zh fixtures, no "Synthetic tap"), so those tiles still show the old state; recheck next sweep.

| MP page → native | Difference seen (screenshot) | Status |
|---|---|---|
| `pages/index/index.wxml` `sec-hero` → `d2-home-offline` (`App/DesignFixtures/D2Fixtures.swift`) | `zh-Hans-d2-home-offline.jpg`: only 首页 + 「网络好像断开了」 + a bottom search field; banner, greeting and city are gone. MP hero is local content (fixed action banners, member info) and stays above the failed rails offline; the session host always passes it. | **Fixed** — fixture uses `HomeFeedFixtureHostView(forceHero: true, scenario: "offline")`, so the shot is what a signed-in player sees offline: banner → greeting / 玩家 · 上海 → the one offline state. App code unchanged. |
| `pages/search2/result` → `d2-search-results` (`App/SearchMapFixtureSupport.swift`) | `zh-Hans-d2-search-results.jpg`: rows "Synthetic topic / Offline Lantern", category "Synthetic culture" and keyword "Lantern" in the Chinese UI. | **Fixed** — `SearchMapFixtureLanguage`: zh rows 示例主题 / 示例活动 / 示例俱乐部 / 示例商家 with 「离线示例 · 关键词」, categories 人文 / 户外, keyword 灯笼; en keeps the pinned English values the UI tests read. |
| `pages/search2/index` → `d2-search` (`SearchMapFixtureHostView`) | `zh-Hans-d2-search.jpg` / `en-d2-search.jpg`: two UI-test capsules 「示例：游客」「示例：切换账号」 above the search title — not on the MP page. | **Fixed** — `SearchMapFixtureHostView(showsTestControls: false)` for the design fixture; the module fixture (UI tests) keeps them. |
| `onTapHomeCity` → city relocate | Still open. Native `HomeCityLocationConsentModel.agree` records consent but never locates; `api/map/reverse-geocode` is sent today only inside `SearchMapService.nearby`, and `CompositionHTTPTransport` admits map reads through `ManualMapReadRoute`, which has no reverse-geocode case. | ~~Not done~~ **Fixed in continue 32** — no reverse-geocode needed: the fix is matched on the device (`HomeCityCentre.nearest`, continue 31). |

## Round 3 continue (9) — 20:45 sweep (build bb76e327c), mp-home sheets zh-Hans + en
| MP page → native view | Difference (screenshot) | Fixed / not |
|---|---|---|
| `pages/activity/detail` → `rep3-activity-detail` (`App/ActivityFixtureSupport.swift`) | `en-rep3-activity-detail.jpg` / `zh-Hans-…`: title "Lantern Market Quest (fixture)" / 灯笼集市探索（示例）, meeting point "(fixture)", about text ends "Offline fixture copy." — debug text on screen. | **Fixed** — plain names 灯笼集市探索 / Lantern Market Quest, 灯笼广场 / Lantern Square, no fixture sentence. No test pins these. |
| `pages/search` → `d2-search` / `d2-search-results` (`App/SearchMapFixtureSupport.swift`) | `en-d2-search.jpg`: category capsule "Synthetic culture"; `en-d2-search-results.jpg`: rows "Synthetic topic" / "Offline Lantern". | **Fixed** — under `--design-fixture` only: categories Culture / Outdoors, rows Lantern Night Walk / Lantern Market Tour / Old Town Walkers, detail "Old Town · Lantern" (zh 老城 · 灯笼). UI-test runs keep the pinned "Synthetic …" values. |
| `pages/index/index` `onAddressTap`, `onHeroBannerTap` | Re-checked: feed 地点 opens Maps (`HomeFeedView.swift:939-987`); banners → 活动列表 / 成为俱乐部 / (成为商家 merchant, gated). | No change needed. |
| `d2-search` 示例内容 / Example content line under 筛选 | Honest offline-example marker (`reader.isOfflineExample`), false for the live reader. | Kept (not shown in production). |

## Round 3 continue (10) — 21:20 coordinator sweep (build 405948d58), home zh-Hans

| MP page → native view | Difference (screenshot) | Fixed / not |
|---|---|---|
| `pages/search2/result/index.wxml:31-32, 67-69` → `App/SearchMapComponents.swift` `SearchMapCard`, `GlobalTemplateResultRow` | `d2-search-results`: large grey boxes with a small kind glyph (fixture runs offline, so no cover URL ever loads). | **Fixed (P18)** — a topic / activity result is a cover card only when a safe cover URL exists (and not offline); otherwise it is a text row (kind label · title · area), no image frame. Club / merchant rows and template results drop the thumbnail the same way (templates keep the MP interaction art when `TemplateShelfArt` has one). |
| `scene-play-activity-detail/index.wxml:13-14` hero → `App/E1ActivityDetailParts.swift` `E1ActivityHero`; fixture `App/DesignFixtures/E1Fixtures.swift` | `rep3-activity-detail`: hero is an empty grey surface. | **Fixed (fixture only)** — new environment value `e1ActivityHeroFixtureCover`; `rep3-activity-detail` / `e1-activity-detail` pass the bundled MP cover `MPAsset.BannerCover.feNight` (`pages/templatedetail/art/covers/topic/fe-night.jpg`, fits Lantern Market). Production: URL cover, else the MP plain surface (unchanged). |

## Round 3 continue (11) — hourly re-scan (sweep still build 405948d58, already covered in continue 10)

Merged `origin/ui/combined-r7` first (clean). All MP pages reachable from `pages/index/index` (activity list, activity detail, topic detail, search2 index/result, club apply via mp-nav) already have rows; scan-entry targets (`pages/team/join`, `pages/userinfo/userinfo`, `pages/activity/official-detail`) are deep links → mp-nav / mp-activity.

| MP page → native view | Difference | Fixed / not |
|---|---|---|
| `pages/index/index.wxml:103-121` `v3-reco-card` → `App/HomeFeedView.swift` `HomeFeedShelfCard` / `HomeFeedShelfLockup` (`zh-Hans-d2-home.jpg`: 「Beta 试玩」 under the date) | MP card order is club (`v3-reco-club`) → tag row (Beta 试玩 · first category · status) → title → `metaLine`. Native drew cover → title → meta → club → tags. | **Fixed** — `HomeFeedShelfLockup(facts:)` draws `HomeFeedFeaturedFacts` between the cover and the title (编辑精选 only; other rails pass nil). Same footnote style, no new strings. |
| `v3-reco-meta` 「编辑精选 · 参加条件以详情为准」 per card | Native shows it once as the rail subtitle (polish-d-r1, so it never sits under the tab bar). | Kept — same copy, once per rail instead of on every card. |
| `pages/search2/index` `search-actions` → `GlobalSearchView.mapSection` | MP has only 在地图上找; native adds a 「更多查找方式」 menu (nearby / public layers / shops when not gated). | Kept — one menu row keeps native-only map entries reachable; noted for the coordinator. |

## Round 3 continue (12) — 22:11 sweep (build 8fa84e4d3), mp-home sheets zh-Hans + en

Sweep build predates continue 11 (编辑精选 card order); home / offline / activity detail / wave-today-club read clean in both languages.

| MP page → native view | Difference (screenshot) | Fixed / not |
|---|---|---|
| `pages/search2/result/index` → `d2-search-results` (`App/SearchMapFixtureSupport.swift`) | `zh-Hans-d2-search-results.jpg`: rows 示例主题 / 示例活动 / 示例俱乐部 / 示例商家 read as placeholders while en shows real names. | **Fixed** — zh design fixture: 灯笼夜行 / 灯笼集市探索 / 老城漫步者 / 灯笼茶馆; UI-test runs (no `--design-fixture`) keep 示例… |
| same, activity row second line | Pin glyph before 老城 · 灯笼 on activity rows only (P18 area line, polish-search). | Kept — P18 marks an activity's area; noted for the coordinator. |

## Round 3 continue (13) — hourly re-scan (sweep still build 8fa84e4d3, covered in continue 12)

Merged `origin/ui/combined-r7` (already up to date). No new coordinator note for mp-home since 22:20. `pages/index/index.js` navigation targets re-listed (`goUser` → 我的 tab, `goRecoHero`/`goTopic` → `pages/topic/index`, `goActivity` → activity detail, banners → `pages/activity/list`, `pages/club/apply`, `pages/merchant/apply` (gated)); every one already has a row. Design-system grep on the 首页 files (`HomeFeedView`, `HomeSearchTabParityViews`, `OfficialEventsBrowserView`, `ActivityDetailView`, `E1ActivityDetailParts`, `TopicDetailView`, `SearchMapComponents`, `GlobalSearchView`): no `.font(.system(size:))`, `.tracking`/`.kerning`, `Color(red:)`, custom fonts or untranslated `Text("…")` literals.

Re-scan of `pages/topic/index/index.wxml` 详情 / 故事 / 路线 against `App/TopicDetailView.swift` + `App/TopicXcxSections.swift`:

| MP page → native view | Difference | Fixed / not |
|---|---|---|
| `topic/index.wxml:292-296` story paywall 解锁完整体验 · price · 立即解锁 · 已购？去票夹 | Present (`TopicDetailView.swift:556-576`). | No change. |
| `topic/index.wxml:357-358` 路线配置中 + 浏览其他主题 | Present (`TopicXcxSections.swift:615-624`). | No change. |
| `topic/index.wxml:437` station card 到店礼 · gift | Present (`shopGift`, `TopicXcxSections.swift:640-644`). | No change. |
| `topic/index.wxml:302-316` 评价: when there are no reviews the 还没有评价 card **is** the only write entry; with reviews 写评价 sits trailing in the rating row, above the list. Native always draws a separate bordered 写评价 button above the section content, so the empty state has two write entries. | ~~Not done~~ **Fixed** (`fdd82efee`: bordered 写评价 hidden when `hasConfirmedNoReviews && preview.isEmpty`, the empty card is the button; UI test asserts no `topic.openReview`). Original note: `TopicFlowTests.testKnownEmptyTopicReviewsUseChineseEmptyStateWithoutZeroStars` pins both `topic.reviews.empty` and the `topic.openReview` button in the empty state, and `tools/check_contextual_flows.py` pins the identifier; changing the accessibility tree of the empty card blind (no simulator) could break that UI test. Next run with a simulator: hide the bordered button when `hasConfirmedNoReviews && preview.isEmpty`, move `topic.openReview` onto the empty card, update the UI test. |

## Round 3 continue (14) — 23:07 sweep (build b3b03703a), mp-home sheets zh-Hans + en

Rebased on `origin/mp/r3-home`. No coordinator item for mp-home at 23:20. Sweep build includes continue 11/12: 编辑精选 card shows Beta 试玩 above the title ✓, zh search rows 灯笼夜行 / 灯笼集市探索 / 老城漫步者 / 灯笼茶馆 ✓, home / offline / activity detail / wave-today-club read clean in both languages.

| MP page → native view | Difference (screenshot) | Fixed / not |
|---|---|---|
| `pages/index/index.wxml:103-121` 编辑精选 card → `d2-home` (`App/HomeFeedFixtureSupport.swift` `HomeFixtureLanguage`) | `zh-Hans-d2-home.jpg` / `en-d2-home.jpg`: card title 「示例街区路线」 / "Sample neighborhood route" reads as a placeholder. | **Fixed** — under `--design-fixture` only: topic 老城灯笼夜行 / Old Town Lantern Walk (area 老城 / Old Town), activity 滨江灯笼漫步 / Riverside Lantern Walk (西岸码头 / West Bund Pier). UI-test runs keep the synthetic names. |

## Round 3 continue (15) — 23:37 sweep (build 793c3190b), mp-home sheets zh-Hans + en

Merged `origin/ui/combined-r7` (clean). Coordinator 23:50: the mp-home 19:15 / 19:50 / 21:20 findings are fixed. Build 793c3190b predates `933ae767e` (continue 14 编辑精选 names), so the card still reads 示例街区路线 there; recheck next sweep.

| MP page → native view | Difference (screenshot) | Fixed / not |
|---|---|---|
| `scene-play-activity-detail/index.wxml:55-62` `{{registrationCountText}} 人已报名` + avatars → `App/ActivityPeopleSection.swift` | `zh-Hans-rep3-activity-detail.jpg` / `en-…`: section 报名玩家预览 / "Participant preview" with a 报名总人数 24 row — the count repeats the 已报名 fact row right above, and the MP title is the count itself. MP also hides the section when there are no registrants. | **Fixed** — section only when `participants` is non-empty, header 「N 人已报名」 / "N going" (`activity.pinned.going %lld`; unknown count → 报名玩家预览), no total row; header keeps id `activity.people.total`. UI test `ActivityFlowTests` label → "12 going"; pin in `test_activity_topic_accessible_summaries.py` updated with a one-line reason. |
| `pages/topic/index/index.wxml:302-316` 评价 empty → `App/TopicDetailView.swift` `Section("topic.comments")` | Continue-13 Not-done row: with no reviews the bordered 写评价 button sat above the 还没有评价 card, which is itself the write entry (two entries). | **Fixed** — the bordered button (`topic.openReview`) shows only when the empty card does not; the empty card button is unchanged (keeps `topic.reviews.empty`). `TopicFlowTests.testKnownEmptyTopicReviewsUseChineseEmptyStateWithoutZeroStars` now asserts no `topic.openReview` in the empty state; `check_contextual_flows.py` still finds the id (its pre-existing failure at line 21, `ContextualTopicPicker`, is unrelated and fails on the base too). With reviews, 写评价 stays above the list (MP: trailing in the rating row) — kept. |
| `scene-play-activity-detail/index.wxml:47-53` `activity-host` (avatar · name · 「发起人 · 主理人」) → `App/ActivityPeopleSection.swift` host row | Native showed avatar + name only. | **Fixed** — `.footnote` `.secondary` role line under the name, new key `activity.people.hostRole` 发起人 · 主理人 / Creator · Host (en + zh-Hans, `docs/port/strings/mp-home-r3.json` + catalog). Shop-hosted activities keep the 主办方 section (MP 商家 role) unchanged. |

## Round 3 continue (16) — 00:10 sweep (build 283dd3b52), mp-home sheets zh-Hans + en

Rebased on `origin/mp/r3-home`, merged `origin/ui/combined-r7` (clean). No new coordinator item for mp-home after 23:50. Sweep shows continue 14 (编辑精选 老城灯笼夜行 / Old Town Lantern Walk ✓); continue 15 is not in this build.

| MP page → native view | Difference (screenshot) | Fixed / not |
|---|---|---|
| `pages/search2/index` → `App/GlobalSearchView.swift` | `zh-Hans-d2-search.jpg` / `en-d2-search.jpg` / `*-d2-search-results.jpg`: a `wifi.slash` 「示例内容」 / "Example content" row under 筛选 — demo wording in the rendered fixture (same class as the 00:20 registration-sheet finding); the MP has no such row. | **Fixed** — hidden under `--design-fixture` via `SearchMapOfflineNoteHiding` (Square's rule); UI tests and offline examples keep it, `isOfflineExample` still keeps writes offline. |

## Round 3 continue (17) — 00:37 sweep (build f8574edab), mp-home sheets zh-Hans + en

Merged `origin/ui/combined-r7` into `mp/r3-home`. No new coordinator item for mp-home after 00:20. Build f8574edab predates continue 16 (`adacc174d`, 示例内容 row), so that row still shows; recheck next sweep.

| MP page → native view | Difference (screenshot) | Fixed / not |
|---|---|---|
| `pages/search2/result/index.wxml:15-16` `cy-tabs variant="chip"` (全部 / 主题 / 活动 / 俱乐部 / 商家, always on the page) → `App/GlobalSearchView.swift` results branch | `zh-Hans-d2-search-results.jpg` / `en-…`: no result tabs. Native puts them in the system scope bar (`.searchScopes(activation: .onSearchPresentation)`), which iOS only draws while the field is focused, so after a search the type filter was invisible. | **Fixed** — when the field is not presented, the same scopes sit above the results as `CYFilterChip` capsules (全部 + each kind with its settled count), bound to the one `searchModel.scope`; the scope bar stays while typing. Id `searchMap.resultScopes`. |

## Round 3 continue (18) — 01:10 sweep (build 907570051), mp-home sheets zh-Hans + en

Merged `origin/ui/combined-r7` into `mp/r3-home`. No new coordinator item for mp-home after 00:20. Build includes continue 16 (no 示例内容 row ✓); continue 17 (result-scope chips) is not in it yet.

| MP page → native view | Difference (screenshot) | Fixed / not |
|---|---|---|
| `pages/search2/result/index.wxml` (no search button; the keyword is confirmed from the field) → `App/GlobalSearchView.swift` `searchMap.submit` | `zh-Hans-d2-search-results.jpg` / `en-…`: a full-width prominent 搜索 / "Search" button sits between 筛选 and the results after the search already ran — a second, dead-looking primary action. | **Fixed** — the button shows only while the current keyword/category has no results on screen and no request running (the suggestions page and an edited query keep it; Maestro flows tap it before results, unchanged). |

## Round 3 continue (19) — 01:40 sweep (build a32387e9b), mp-home sheets zh-Hans + en

Merged `origin/ui/combined-r7` into `mp/r3-home`. No new coordinator item for mp-home after 23:50. Build includes continue 17 (result-scope chips ✓ in both languages); continue 18 (no 搜索 button above results) is not in it yet.

| MP page → native view | Difference (screenshot) | Fixed / not |
|---|---|---|
| `pages/activity/detail` `activity-hero` status tag (light text on the cover) → `App/E1ActivityDetailParts.swift` `E1ActivityHero` | `zh-Hans-rep3-activity-detail.jpg` / `en-…`: the 已结束 / "Ended" word and its checkmark render in `.secondary` grey over the bright part of the photo — barely readable (fails 4.5:1). | **Fixed** — the ended state reads in `palette.onCoverFg` (footnote semibold, id `activity.detail.state`), and the hero scrim darkens earlier (0.5 at 25 %, 0.75 at 50 %) so the status line sits on shade. Upcoming / live keep the tinted `CYStatusChip`. |

## Round 3 continue (20) — 02:10 sweep (build 41374363f), "Next round" list (P23–P31)

Merged `origin/ui/combined-r7` (clean). No open coordinator item for mp-home; every 首页-reachable MP page already has a row. Sweep build includes continue 18 (no 搜索 button above results ✓); continue 19 (已结束 on the hero) is not in it yet.

| MP page → native view | Principle → change | Fixed / not |
|---|---|---|
| `subpackageMember/components/cy/scene-play-activity-detail/index.wxml:29-38` activity-meta (分类 / 集合点 / 已报名, MP order kept) → `App/ActivityDetailView.swift` `ActivityDetailMetaSection` | P28 facts as icon rows: `zh-Hans-rep3-activity-detail.jpg` showed plain label/value rows. Each `LabeledContent` label is now a system `Label` with a leading SF Symbol (`tag` / `mappin.and.ellipse` / `person.2`, `.secondary`, hidden from VoiceOver); values, ids, the Maps button and "—" for unknown unchanged. | **Fixed** (`rep3-activity-detail`). P28's date row + Add to Calendar was ~~not done~~ **fixed in continue 34** (hero date line, system event editor): the MP shows the time in the hero, not in activity-meta, and EventKit UI needs a usage string + device check. |

## Round 3 continue (21) — 02:10 sweep (build 41374363f), mp-home sheets zh-Hans + en

Merged `origin/ui/combined-r7` (clean). No open coordinator item for mp-home; sweep build unchanged since continue 20.

| MP page → native view | Difference (screenshot) | Fixed / not |
|---|---|---|
| `pages/search2/result/index.wxml:67-76` `result-card` (`__type` text → `__title` → `__detail` text) → `App/SearchMapComponents.swift` `SearchMapCard.textColumn` | `zh-Hans-d2-search-results.jpg`: the activity row alone draws a `mappin.and.ellipse` glyph before its area line, and every kind line is a `Label` whose icon pushes 主题 / 活动 … right of the title's edge — four rows, two leading edges. MP has plain type and detail text. | **Fixed** — kind and detail are plain `Text` lines (caption / subheadline, `.secondary`) for every kind, so title, kind and area share one leading edge; cover cards and the no-cover kind icon in `coverImage` unchanged. |
| 首页 Today card (native `HomeTodayCard`, eyebrow 今天 · 俱乐部活动) → `App/HomeFeedView.swift` `HomeTodayCard.meta` | `zh-Hans-wave-today-club.jpg`: eyebrow says 今天, then the meta line repeats the full date 「2026年11月27日 18:14 · 老城」. | **Fixed** — a start on the same day (card time zone) shows the time only (「18:14 · 老城」 / "6:14 PM · Old Town"); a ticket starting tomorrow (the ±24 h window) keeps the abbreviated date; unknown time stays "—". |

## Round 3 continue (22) — 03:15 sweep (build ad55acd94), "Next round" item 2 (motion and feedback)

No open coordinator item for mp-home (03:15: "no new findings"); the sweep build predates continue 21. Re-checked `search2/result` pagination (没有更多了 + 重新搜索 ghost button, MP `index.wxml:82-86`) and result-card tags — native matches.

| MP page → native view | Principle → change | Fixed / not |
|---|---|---|
| `pages/search2/result/index.wxml:15-16` `cy-tabs variant="chip"` → `App/GlobalSearchView.swift` `resultScopeChips` | Motion/feedback: switching 全部 / 主题 / 活动 … gave no feedback. `.sensoryFeedback(.selection, trigger: searchModel.scope)` on the chip row, as a segmented control ticks. | **Fixed** (`d2-search-results`; haptics need a device). |
| `pages/index/index` greeting row city picker (`onTapHomeCity` menu) → `App/HomeFeedView.swift` | Motion/feedback: choosing a city gives no haptic. | **Not done, by contract** — `test_native_design_motion.test_content_animation_is_local_and_not_a_refresh_success` forbids `sensoryFeedback` in `HomeFeedView.swift`; left as is. |

## Round 3 continue (23) — 04:00 sweep (build 733bfb368), "Next round" item 3 (all states)

Merged `origin/ui/combined-r7` (clean). Sweep `mp-home/sheet-zh-Hans.jpg` / `sheet-en.jpg` (build 733bfb368): no new coordinator finding for mp-home; d2-home / d2-home-offline / d2-search / d2-search-results / wave-today-club / rep3-activity-detail read correctly in both languages (search field is the system `.searchable`, 类别 capsules one line, result rows text-only, activity hero with cover).

| MP page → native view | MP state | Difference | Fixed / not |
|---|---|---|---|
| `pages/search2/result/index.wxml:23` `cy-empty` 没有找到 → `App/GlobalSearchView.swift` results branch (`globalSearch.empty`) | empty result list | State existed but no design fixture showed it, so the sweep never checked it. | **Added** fixture `d2-search-empty` (`SearchMapFixtureReader(.empty)` + the localized keyword) in `App/DesignFixtures/D2Fixtures.swift` / `DesignFixtureRegistry.swift`; UI test `Tests/AppUITests/Fixture_d2_search_emptyTests.swift` (en + zh-Hans screenshot, no raw keys). |
| `pages/search2/result/index.wxml:23` `cy-error` 没能完成搜索 + 重试 → `GlobalSearchView` `SearchMapIssue("globalSearch.failed")` | request failed | Same: no fixture. | **Added** fixture `d2-search-failed` (`SearchMapFixtureReader(.failure)`) + `Fixture_d2_search_failedTests.swift`. Coordinator: please add both ids to the mp-home sweep row. |

## Round 3 continue (24) — sweep still build 733bfb368, "Next round" item 3 (all states, 首页)

Merged `origin/ui/combined-r7` (clean). No open coordinator item for mp-home (04:00: "no new findings").

| MP page → native view | MP state | Difference | Fixed / not |
|---|---|---|---|
| `pages/index/index.wxml:246` `cy-empty` 暂时没有主题 (rails hidden when empty, `:84/:133/:170` `wx:if`) → `App/HomeFeedView.swift` | empty 首页 | Native already hides empty rails and shows `homeFeed.topicsEmpty` under the feed tabs, but no fixture showed it. | **Added** fixture `d2-home-empty` (`HomeFeedFixtureReader` scenario `empty`) + `Tests/AppUITests/Fixture_d2_home_emptyTests.swift`. |
| `pages/index/index.wxml:92` `cy-error` 编辑精选加载失败 + 重试 (other rails load) → `HomeFeedView.section` (`mpfresh.home.sectionFailed.recommended`) | one rail failed | Only the all-down offline state had a fixture. | **Added** scenario `sectionFailed` (编辑精选 throws 503, 附近活动 / feed load) and fixture `d2-home-failed` + `Fixture_d2_home_failedTests.swift`. Coordinator: please add `d2-home-empty`, `d2-home-failed` (and `d2-search-empty`, `d2-search-failed`) to the mp-home sweep row. |

## Round 3 continue (25) — sweep 11-28 ~04:50 (build 13a6690eb), mp-home (P2) wave-today-club

Merged `origin/ui/combined-r7` (receipts of other lanes / design-consistency tool taken from combined; fixture registry kept both sides). Screenshot `en-wave-today-club.jpg` / `zh-Hans-wave-today-club.jpg`: one small text card at the top of an empty screen.

| MP page → native view | Difference | Fixed / not |
|---|---|---|
| 首页 Today card (native-only `HomeTodayCard`; the MP `pages/index/index.wxml` has no Today card, so no MP section is added or reordered) → `App/HomeFeedView.swift` `HomeTodayCard`, new `App/HomeTodayMeetingPointMap.swift` | Card was eyebrow + title + one meta line + button: no image, no place, nothing below. | **Fixed** — full card: 16:9 cover (fixture: bundled MP `clubCityCamera` via `homeTodayFixtureCover`, production: safe https cover, else text-only), P28 fact icon rows (`clock` time, `mappin.and.ellipse` place) instead of the `·` meta line, and a fixed meeting-point map snippet (system `Map`, one `Marker`, no gestures, tap opens Apple Maps) when the candidate has a `meetingPoint`; `@ScaledMetric` height capped at 220 pt. VoiceOver keeps the one combined card label (time · place). Fixture `wave-today-club` gets the Old Town meeting point. |

## Round 3 continue (26) — next page without a row: `pages/searchmap` (Search → 在地图上找)

No open coordinator item for mp-home: sweep 05:15 (build a4142df0d) predates continue 25; the other mp-home tiles read correctly in en + zh-Hans. Gates: generate_project OK · scaffold PASS · a11y lint 0 new · contract ratchet new 0 (52/52) · design consistency PASS.

| MP page → native view | MP sections present | Difference | Fixed / not |
|---|---|---|---|
| `pages/searchmap/index.wxml` → `App/SearchMapExplorerView.swift`, `App/SearchMapResultsCapsule.swift`, `App/SearchMapActivityCard.swift`, `App/SearchMapFilterSheet.swift` | search + 筛选 row ✓ (`.searchable` + 筛选 button), offline bar ✓, map ✓, result capsule (loading / empty / error / N 个结果 · N 个只在列表显示) ✓, 全部结果 sheet (正在更新商家节点… → error / empty / loading → refresh/page inline error → list → 加载更多) ✓, actItem (point label, categories, 关联主题路线, address, time) ✓, filter sheet (商家发现 / 日期 / 价格 / 排序 最近) ✓ | Selected-marker sheet `smap-sel-cta`: MP = 查看活动详情 (primary) + 查看关联主题 (ghost, when linked). Native had no details button (only the tappable card) and 查看关联主题 as an unstyled text button. | **Fixed** — `.borderedProminent` 查看活动详情 / View activity details (`searchMap.w208.viewActivity`, id `searchMap.selected.viewActivity.<id>`) then `.bordered` 查看关联主题 / View related topic, both full width, `.large`. Contract pin re-pinned with a one-line reason (`test_global_search_category_recovery.py`). |
| same → `App/SearchMapFilterSheet.swift` (explorer mode) | 筛选 sheet: 商家发现 / 日期 / 价格 / 排序 + 重置 / 搜索 | Native order was 城市搜索选项 (标签, 城市角色, 排序) → 类别 → 日期 → 价格: sort sat first and category was split from tag / city role. | **Fixed** — one 商家发现 / Find shops section (category picker + its loading/failed/empty rows, then 商家标签, 城市角色), then 日期, 价格, and 排序 (最近) last, as the MP. Global-search mode (no city options) unchanged. New key `searchMap.merchantDiscovery` (en + zh-Hans, also in `docs/search-map-localizations.json`); hash pin re-pinned with a reason. |
| same | — | MP is map-first (full-screen map, 定位 button, location-error bar over the map); native is a scrolling column (filters → layers → 搜索此区域 → map → capsule → rows). | **Not done** — a full-screen map restructure of a 714-line view with read-ownership/pagination guards is not safe blind (no compiler/simulator); needs a simulator run. Section order inside the column follows the MP. |
| same | — | 全部结果 sheet draws a separate 在地图中打开 row under each card; MP makes the card's address row the tap target. | **Kept** — SwiftUI cannot nest the address button inside the card button; the visible row is the 44 pt target (R7-PC-A5-5). |

## Round 3 continue (27) — sweep 05:38 (build 7a7d2708a), mp-home sheets zh-Hans + en; "Next round" item 3

Merged `origin/ui/combined-r7` (clean). Gates: generate_project OK · scaffold PASS · a11y lint 0 new · contract ratchet new 0 (52/52) · design consistency PASS. No open coordinator item for mp-home; d2-home / d2-home-offline / d2-search / d2-search-results / rep3-activity-detail read correctly in both languages.

| MP page → native view | Difference | Fixed / not |
|---|---|---|
| 首页 Today card (native-only) → `App/DesignFixtures/WaveFixtures.swift` | `zh-Hans-wave-today-club.jpg` / `en-wave-today-club.jpg`: the 16:9 cover is a huge black camera glyph — `clubCityCamera` is the MP template **icon** (`images/interaction-templates/club-city-camera.svg`), not a photo. | **Fixed** — fixture cover is the MP photo `pages/templatedetail/art/covers/game/city-camera.jpg` (`MPAsset.BannerCover.cityCamera`, a street-market photo matching 老城摄影漫步). Production unchanged. |
| `pages/activity/list/index` (banner 和朋友报名活动 target) → `App/OfficialEventsBrowserView.swift` | Page never appeared in the sweep: only `e1-official-empty` existed, and the shared `OfficialEventSyntheticFixtures` rows are English "Synthetic …" names (pinned by contract tests, so not edited). MP states: content list, cy-error 活动列表没能打开 + 重试, cy-empty. | **Added** `HomeActivityListFixtureReader` (`App/DesignFixtures/HomeActivityListFixtures.swift`, offline, `tt(en, zh)` names/cities/subtitles, live / upcoming / ended statuses, real participant counts and start times) and fixtures `rep3-activity-list` (content, pushed in a stack like the banner) + `rep3-activity-list-failed` (503 → the MP error state with retry), UI tests `Fixture_rep3_activity_list{,_failed}Tests.swift` (en + zh-Hans, no raw keys). Coordinator: please add both ids to the mp-home sweep row. |

## Round 3 continue (28) — function audit 11-28 P2-2 (mp-home)

Merged `origin/ui/combined-r7` (pbxproj regenerated). Gates: generate_project OK · scaffold PASS · a11y lint 0 new · contract ratchet new 0 (52/52) · design consistency PASS. Level B (Crafted) pages; no visual change except one secondary button.

| Audit item → MP → native | Difference | Fixed / not |
|---|---|---|
| **P2-2a** topic-template share → MP `pages/templatedetail/topic-detail/index` `onShareAppMessage` path → `Core/PublicContentShareLink.swift` `topicTemplate(id:)` (caller `App/DiscoveryTemplateDetailView.swift:368`) | Share sent the bare path text `/pages/templatedetail/topic-detail/index?id=` because the helper only accepted `.content` parses, although `UniversalLinkParser` already types this page as `.miniProgramPage` and `MPReviewedPageScreen` opens it (PC-A-8-1). | **Fixed** — built through `reviewedPage` (parse-back check kept), so the share is `https://www.chengyinhub.com/pages/templatedetail/topic-detail/index?id=N`; copy-text fallback now nil. Test `PublicContentShareLinkTests.testTopicTemplatePathIsNotParsedSoOnlyTheMiniProgramPathIsCopied` (name kept for the CI manifest) asserts the URL. |
| **P2-2b** activity share → MP `pages/activity/detail/index.js:47` `onShareAppMessage` (`buildActivityShare` path `?id=`) → `App/ActivityDetailView.swift` share sheet → `App/CatalogShareCardView.swift` | Share was an image only, with no way back to the activity. | **Fixed** — new `PublicContentShareLink.activity(id:)` (parsed `.content(.activity)` only); `CatalogShareCardView(link:)` shows a `.bordered` 分享链接 / Share link `ShareLink` under 分享图片 once the image is ready (`share.card.shareLink`, en + zh-Hans). Referral `ref` not added (MP gets it from the server; no app route). Test `testActivityShareCarriesTheParsedActivityLink`. |
| **P2-2c** topic 举报 / 屏蔽作者 → MP topic owner `memberId` → `App/TopicDetailView.swift` `UGCSafetyMenuButton` | Presentation had only `authorName: clubName`, so 屏蔽 blocked locally by name with no memberID. | **Fixed** — passes `authorMemberID: value.ownerMemberID` (already decoded from `memberId`, R7-PC-B1-12); `canActOnAuthor` still hides it on the viewer's own topic. |
| **P2-3a** map search without the known area → MP `pages/searchmap/index.js:1047-1072` (`onLoad` → `getList()` at once around the known position / default centre) → `App/SessionHomeFeedView.swift` map button → `App/GlobalSearchLinksAndTemplates.swift` `SessionLinkedSearchView` → `SearchMapExplorerView` | The 首页 map opened with `area == nil`: disabled 搜索此区域 and the 请选择区域 prompt, although the app already knows the area. | **Fixed** — `SessionLinkedSearchView(initialArea:)`; 首页 passes `homeMapArea` = `session.roamArea`, else the centre of the 首页 city label via the existing (previously unused) `HomeCityCentre` table. Reads no device location. Unknown city keeps the prompt. The explorer then shows the area title and an enabled 搜索此区域 (reads stay user-started, manual read ownership unchanged). |
| **P2-3b** city consent card 同意 never locates | — | **Not done** (same as the `onTapHomeCity` row above): needs a foreground fix → reverse-geocode with a transport admission rule; device check required. |
| **P2-3c** city rail asks for location on 首页 load | `App/CityKit/CityHomeRail.swift` task → `cityCaptureFix()` | **Fixed** (continue 29) — the ranked list gives P2-3 to mp-home and the rail renders on 首页: the task now takes a device fix only when location is already `authorizedWhenInUse/Always`, else the chosen `roamArea`; no primer or system prompt without a tap (MP `index.js` locates only after consent / city tap). Store, reads and the roam surfaces untouched (mp-roam). |
| **P2-3d** 关联玩法模板 rows not tappable → MP `scene-play-activity-detail/index.wxml:69` `goTemplateDetail` → `templatedetail?id=&scope=my` → `App/ActivityAssociatedPlaysSection.swift` | Rows are read-only by an earlier privacy decision ("the myinfo grant is not inherited"; `ActivityAssociatedPlaysTests.testAllowedResponseReadsOnlyThreeDisplayFieldsAndKeepsReturnedOrder` pins that no `id`/`imgUrl` is decoded). | **Not done — needs coordinator decision**: MP opens `scope=my` (the organizer's own-template read), which a viewer cannot use; the safe native target would be the public `templatedetail?id=` read, which changes a pinned privacy contract. |


## Round 3 continue (30) — sweep 11-28 ~06:48 (build ffeef67c7), mp-home sheets zh-Hans + en; 07:05 states note

Merged `origin/ui/combined-r7` (clean). `sheet-zh-Hans.jpg` / `sheet-en.jpg`: d2-home-offline, d2-home, d2-search-results, d2-search, rep3-activity-detail, wave-today-club read correctly in both languages; no open coordinator item for mp-home. Every `pages/index/index.js` target already has a row. Level B (Crafted).

| MP page → native view | Difference | Fixed / not |
|---|---|---|
| `pages/index/index.wxml:246,283` `cy-empty` 暂时没有主题 / 暂时没有活动 → `App/HomeFeedView.swift` `streamSection` (coordinator 07:05, `d2-home-empty`, listed under mp-states; the file is mp-home's) | The empty `ContentUnavailableView` offered no next step. The MP empty has a title only; its next step on this page is the other feed tab. | **Fixed** — one `.bordered` action in the `ContentUnavailableView` `actions:` switches the system picker: 看看活动 / See activities on 主题, 看看主题 / See themes on 活动 (`homeFeed.empty.seeActivities` / `.seeTopics`, en + zh-Hans, id `homeFeed.empty.switchKind`); the query change reloads through the existing `.onChange(of: query)`. Title, icon, keyword hint and `homeFeed.empty` id unchanged (`HomeFeedFlowTests.testEmptyStateIsNotAnError` still holds). |

## Round 3 continue (31) — function audit P2-3b (mp-home)

Merged `origin/ui/combined-r7` (clean; fix/1128-* receipts arrived). No new coordinator item for mp-home since 07:05. Level B (Crafted).

| MP page → native view | Difference | Fixed / not |
|---|---|---|
| **P2-3b** `pages/index/index` city consent 同意 → MP `getHomeCityLocation` → `App/SessionHomeFeedView.swift` `agreeAndLocateHomeCity()` + `HomeCityCentre.nearest(to:)` | 同意 recorded consent but never located the city. | **Fixed** — after `cityConsent.agree` (consent write unchanged), one foreground fix through the existing `session.cityCaptureFix()` (the tap is the permission ask; `RuntimeNativeLocationProvider` asks only when not determined), matched **on the device** to the nearest supported 首页 city within 100 km (great-circle); the coordinate is never sent, so no reverse-geocode route or transport admission is needed. No fix / out of range keeps the label. Test `HomeCityCentreNearestTests` (Shanghai, Hangzhou vs Shanghai, New York → nil). Tap-to-relocate on the city label (`onTapHomeCity`) stays the MP menu pick. |

## Round 3 continue (32) — sweep 07:26 UTC (build 3348aa51f), `d2-search` 类别

Merged `origin/ui/combined-r7` (clean, 124 commits incl. fix/1128b-*). Gates: generate_project OK · scaffold PASS · a11y lint 0 new · contract ratchet new 0 (52/52) · design consistency PASS. `sheet-zh-Hans.jpg` / `sheet-en.jpg`: d2-home, d2-home-offline, d2-search-results, wave-today-club, rep3-activity-detail read correctly; no open coordinator item for mp-home. Level B (Crafted).

| MP page → native view | Difference | Fixed / not |
|---|---|---|
| `pages/search2/index` 类别 (`categoryList`, icon per `utils/category-icon.js`) → `App/SearchMapComponents.swift` `SearchCategorySymbol` | `en-d2-search.jpg`: English category names have no icon rule (MP rules are Chinese only), so every US-market category gets the neutral `storefront` glyph. | **Fixed** — each MP rule also matches English word starts, case-insensitive with `\b` (Food → fork.knife, Photography → camera, Culture → book, Night walks → star, Family → person.2; "Party"/"Brunch" stay neutral). Chinese rules and order unchanged. Test `SearchCategorySymbolTests`. |
| same → `App/SearchMapFixtureSupport.swift` (`d2-search` design fixture) | `zh-Hans-d2-search.jpg` / `en-d2-search.jpg`: the 类别 card held one capsule (人文 / Culture with the shop glyph), reading as a stray chip rather than the MP category grid. | **Fixed** — under `--design-fixture` only: 文化 / 户外 / 美食 / 摄影 / 夜游 / 亲子 (en Culture / Outdoors / Food / Photography / Night walks / Family), each with its MP icon; UI-test runs keep the pinned synthetic list. |
| `pages/index/index` `onTapHomeCity` → `getHomeCityLocation({ userInitiated: true })` (index.js:1294-1330, 1438) → `App/HomeSearchTabParityViews.swift` city `Menu`, `App/SessionHomeFeedView.swift` `relocateHomeCity()`, `App/HomeCityLocationConsentHost.swift` `userAsksToLocate` | Tapping the city only offered the manual list; the MP tap re-locates from the device (consent read first; REVOKE stops; no agreement shows the consent prompt; the manual `cy-dropdown` is the fallback). | **Fixed** — signed-in only, the menu's first item is 使用当前位置 / Use current location (`location` symbol, divider, then the 20 MP cities; id `homeIndex.hero.city.locate`, key `homeIndex.hero.useCurrentLocation` en + zh-Hans). It reads the consent baseline: REVOKE → nothing (MP), no agreement → the consent card comes back (a local 暂不 is cleared, the user asked), agreement → one foreground fix matched on the device to the nearest 首页 city (coordinate never sent). Guests keep the menu only (MP guest path). New `HomeCityLocationConsentRecord.isRevoked`, test `HomeCityLocationConsentRevokeTests`. |


## Round 3 continue (33) — ADA audit 11-28 (`audit/1128-ada`) mp-home rows: `d2-home`, `d2-home-offline`

Merged `origin/ui/combined-r7` (clean). Gates: generate_project OK · scaffold PASS · a11y lint 0 new · contract ratchet new 0 (52/52) · design consistency PASS. Sweep still build 3348aa51f (covered in continue 32); no open coordinator item, no Not done row that can be closed without a simulator. Level B (Crafted).

| MP page → native view | Difference | Fixed / not |
|---|---|---|
| `pages/index/index.wxml:44-48` `v3-hero-mem` (member badge + 玩家 · city) → `App/HomeSearchTabParityViews.swift` `greetingRow` | ADA `d2-home` + coordinator 15:09: the role read as a purple (`.rare`) chip beside the secondary city — a second accent on a clean row. | **Fixed** — role (玩家 / merchant) is a system `Label` in `.secondary` with its glyph, the same treatment as the city beside it; id `homeIndex.hero.role` kept. |
| `utils/index/home-greeting.js` `homeGreeting` (guests and default nicknames 城瘾用户 / 微信用户 / 旅人 / `用户\d+` are not named) → `Core/HomeSearchTabParity.swift` `greetingText` | Native addressed guests as 旅人 / Traveler and default nicknames by name; ADA: zh question had no "？". | **Fixed** — new `isPlaceholderNickname` (MP list + "Traveler"); placeholder → 今天去哪？ / Where to today?, named → 阿明，今天去哪？ / Where to today, Mia? (PL-54 wording kept). `HomeSearchTabParityTests` updated (微信用户, 用户123, 用户小明, en Mia). |
| `pages/index/index.wxml:123` reco meta 编辑精选 · 参加条件以详情为准 → `App/HomeFeedView.swift` 编辑精选 header subtitle (`homeFeed.editorsPicksFootnote`) | ADA: the zh subtitle repeats the section title right under it; the en line is long. | **Fixed** — zh 参加条件以详情为准, en "Check each page for entry rules" (MP disclaimer kept, repeat dropped). |
| `pages/index/index` load failure → `HomeFeedView.feedDownState` / empty `actions:` | ADA `d2-home-offline`: Retry rendered as a small capsule. | **Fixed** — `.bordered` + `.controlSize(.regular)` on Retry and on the empty-state 看看活动 / 看看主题 button. |
| `pages/activity/detail` / `pages/topic/index` share + 举报 (MP: share in the page, 举报 in the `···` action sheet) → `App/ActivityDetailView.swift`, `App/TopicDetailView.swift` toolbar, `App/UGCSafetyComponents.swift` `UGCSafetyMenuButton` | ADA `rep3-activity-detail`: Report showed as a top-level flag icon in the bar. | **Fixed** — new opt-in `moreGlyph:` draws the standard `ellipsis.circle`; the menu (举报 / 屏蔽 / 联系客服) and its VoiceOver label "安全选项：举报或屏蔽" are unchanged. Only these two mp-home pages opt in; other callers keep their label. |
| ADA `d2-home` banner (black slab, custom dots) | Banner art is the fixture's bundled illustration; dots follow MP `v3-hero-dots` with system colours. | Not changed — art is content; owner-approved banner treatment (13:34 / 15:09) stays. |
## Round 3 continue (34) — P28 Add to Calendar (continue-20 Not done)

Merged `origin/ui/combined-r7` (clean; incl. fix/1128b-social, fix/1128b-team-reg). Sweep `docs/sweeps/latest` is still build 3348aa51f (covered in continue 32); no new coordinator item for mp-home. Every `pages/index/index.js` target and the activity list's targets already have a row (official-detail / official-inbox / official-mine are mp-activity; `topic/pricing` is owner-only → mp-publish). Level B (Crafted).

| MP page → native view | Difference | Fixed / not |
|---|---|---|
| `subpackageMember/components/cy/scene-play-activity-detail` `activity-hero__date` (活动时间 · start – end) → `App/E1ActivityDetailParts.swift` `E1ActivityHero`, new `App/ActivityAddToCalendar.swift` | P28: the time row has no calendar action (continue-20 Not done). MP keeps the time in the hero, so the action goes there, not into activity-meta (no MP section added or moved). | **Fixed** — a small `.bordered` 添加到日历 / Add to Calendar (`calendar.badge.plus`, id `activity.detail.addToCalendar`, hint key `activity.calendar.add.hint`, en + zh-Hans) under the hero date line, **upcoming activities only** (ended / live / undated show nothing — no dead control). Tap opens the system `EKEventEditViewController` in a sheet prefilled with name, start, end (start + 1 h when the end is missing or not after the start) and 地点 (addressName, else address). iOS 17+ runs the editor out of process, so no calendar permission and no Info.plist key; nothing is saved unless the player taps Add. Test `ActivityCalendarDraftTests` (range + place, 1 h default, ended / undated → nil). |

## Round 3 continue (35) — ADA `rep3-activity-detail` people + date line

Merged `origin/ui/combined-r7` (one `Localizable.xcstrings` conflict: kept every key of both sides, ours only adds keys). Sweep still build 3348aa51f; no open coordinator item for mp-home. Level B (Crafted).

| MP page → native view | Difference | Fixed / not |
|---|---|---|
| `subpackageMember/components/cy/scene-play-activity-detail/index.wxml:55-62` `.activity-people` (wrapping row of 64 rpx `cy-avatar`s, no names, each `goUserInfo`, aria-label 查看…主页) → `App/ActivityPeopleSection.swift` | ADA `rep3-activity-detail`: "Registered 24 people" has no visible people; native drew one list row per registrant (avatar + name + chevron) — a long list where the MP shows a compact avatar wrap. | **Fixed** — the 「N 人已报名」 section is one row of a `LazyVGrid(.adaptive(44…56))` of scaled 32 pt avatars (44 pt targets, `.borderless` buttons → the same profile), name as the VoiceOver label + hint 查看主页; read-only registrants stay non-buttons with id `….readOnly`. Identifiers `activity.people.participant.N` unchanged, so `ActivityFlowTests.testPeopleOpenExactProfiles…` and the contract pins still hold. Host row unchanged (MP `activity-host` keeps name + role). |
| `scene-play-activity-detail` `activity-hero__date` 活动时间 · start – end → `App/E1ActivityDetailParts.swift` (`activity.hero.when %@`) | ADA: zh hero reads 活动时间 · date, en showed the bare date. | **Fixed** — en "When · %@" (catalog + `docs/port/strings/mp-home-r3.json`), same line shape in both languages. |

## Round 3 continue (36) — sweep build 0446d1c4f check

Merged `origin/ui/combined-r7` (one `Localizable.xcstrings` conflict: both HEAD hunks were empty, took theirs; JSON valid). Gates: generate_project OK · scaffold PASS · a11y lint 0 new · contract ratchet new 0 (52/52) · design consistency PASS. Level B (Crafted).

| Screenshot (`docs/sweeps/latest/mp-home`, build 0446d1c4f) | Check | Result |
|---|---|---|
| `zh-Hans/en-d2-home` | large title 首页 → banner + dots → greeting (role/city secondary) → 编辑精选 (short subtitle, Beta 试玩 row) | ✓ matches OWNER RULE 2 order; no change |
| `zh-Hans/en-d2-home-offline` | offline `ContentUnavailableView` under the hero, `.bordered` 重试 | ✓ |
| `zh-Hans/en-d2-search`, `d2-search-results` | 推荐搜索 / 类别 capsules wrap; scope chips with counts; text rows (P18); 没有更多了 + 重新搜索 | ✓ |
| `zh-Hans/en-rep3-activity-detail` | `···` + share toolbar, ended hero 已结束 + 活动时间 / When line, P28 icon fact rows | ✓ |
| `zh-Hans/en-wave-today-club` | full card: photo cover, time/place icon rows, meeting-point map, 查看活动 | ✓ (component fixture, no nav bar by design) |
| `fix/1128c-ai-showcase` AI card merged at the head of 编辑精选 | owner AI item (12:25), not this lane's; MP order of the other sections unchanged | left to that worker |

Receipt hygiene: the topic 评价 empty-state row (two write entries) was already fixed in `fdd82efee`; marked fixed above. No open coordinator item for mp-home; remaining Not done rows need a simulator/device or the P2-3d decision.
## Round 3 continue (37) — activity detail 集合点 map snippet (level B, P28)

Rebased onto continue 36 (same merge of `origin/ui/combined-r7`). Sweep build 0446d1c4f (`sheet-zh-Hans.jpg`, `sheet-en.jpg`): no open coordinator item for mp-home; all `pages/index` targets already have rows, so this run re-scanned `zh-Hans-rep3-activity-detail.jpg`. Level B (Crafted).

| MP page → native view | Difference | Fixed / not |
|---|---|---|
| `scene-play-activity-detail/index.wxml:34` 集合点 row (`hasLocation` → `openLocation`) → `App/ActivityDetailView.swift` `ActivityDetailMetaSection` | OWNER RULE 3 level B asks for a map snippet for every place (P28, as on the 首页 Today card); the detail showed 集合点 as text only. MP content unchanged: still one 集合点 fact with the same Maps target, no new section. | **Fixed** — when the activity has valid coordinates, the shared static `HomeTodayMeetingPointMap` (one marker, `interactionModes: []`, no hit testing, labelled + hinted, tap → Apple Maps) sits right under the 集合点 row (id `activity.detail.meetingPointMap`); no coordinates → no snippet. `rep3-activity-detail` fixture now carries the 灯笼广场 coordinate. Contract pins updated (`test_activity_design_structure`, `test_activity_registration_parity_w2_06`, `test_accessibility_hardening_wave`). |
| `search2/index.wxml` / `search2/result/index.wxml` vs `d2-search(-results)` | Re-checked: 推荐搜索, 类别, 在地图上找, result chips, 没有更多了 + 重新搜索 all in MP order. | No change. |

## Round 3 continue (38) — ADA `d2-search-results` rows and scope chips

Merged `origin/ui/combined-r7` (one `Localizable.xcstrings` conflict: the HEAD hunk was empty and ours added no unique keys; took theirs). Gates: generate_project OK · scaffold PASS · a11y lint 0 new · contract ratchet new 0 (52/52; `test_global_search_category_recovery` hash re-pinned with a one-line reason) · design consistency PASS. Sweep still build 0446d1c4f (covered in continue 36); no open coordinator item, the Not done rows above all need a simulator/device or the P2-3d decision, and every 首页-reachable MP page already has a row, so this run took the remaining ADA `d2-search-results` items. Level B (Crafted).

| MP page → native view | Difference | Fixed / not |
|---|---|---|
| `pages/search2/result/index.wxml:37,72` `result-card__detail` = `utils/discover-search.js` `decorateItem` detail (topic / activity → addressName, club → city, shop → cityRole ‖ address) → `App/SearchMapFixtureSupport.swift` `rowDetail` (design fixture of `GlobalSearchView`) | ADA + `en/zh-Hans-d2-search-results.jpg`: every row's second line read "Old Town · Lantern" / 老城 · 灯笼 — the query echoed four times instead of the per-type place line. | **Fixed** — the design fixture now gives each kind its MP-shaped line (Hefang Street · Old Town / 河坊街 · 老城区, Lantern Square / 灯笼广场, Hangzhou / 杭州, City stop · 88 Hefang Street / 城市驿站 · 河坊街 88 号). Non-fixture UI-test runs keep the pinned "Offline <keyword>" / 离线示例 text. |
| `search2/result` `cy-tabs variant="chip"` → `App/GlobalSearchView.swift` `resultScopeChips` | ADA `zh-Hans-d2-search-results.jpg`: the chip row was cut flat at the row inset (「商」 half visible), so it did not read as scrollable. | **Fixed** — `.scrollClipDisabled()` on the chip scroll view (same as the 首页 city rail): the chips run on to the screen edge. Selection, counts, haptic and ids unchanged. |
| ADA `d2-search` "Filters sits alone in a full card" (MP `search2/index.wxml`: 筛选 sits beside the field) → `App/GlobalSearchView.swift` first section | A trailing toolbar 筛选 button would match the MP row better, but the view has no `.toolbar` today and if any host lacks a navigation container the toolbar would not show, leaving 筛选 with no entry point. | **Not done** — needs a simulator pass over every host (首页 push, search tab, map explorer) before moving it; the row stays (documented Mail/Files pattern). |
| ADA `d2-search-results` "No more results / Search again footer card does not need to exist" | MP `search2/result/index.wxml:82-86` has 没有更多了 + 重新搜索 (ghost) at the end of the list. | Not changed — MP content (OWNER RULE). |

## Round 3 continue (39) — planning audit H-05e+ (guest 俱乐部 search lane)

Merged `origin/ui/combined-r7` (one `Localizable.xcstrings` conflict: ours only kept `registration.result.viewTicket`, which no Swift file uses any more; took theirs). Gates: generate_project OK · scaffold PASS · a11y lint 0 new · contract ratchet new 0 (46/46; `tools/check_search_map.py` credential count 3 → 2 and `test_global_search_category_recovery` SearchMapService hash re-pinned, each with a one-line reason) · design consistency PASS. Sweep still build 0446d1c4f (covered in continue 36); no open coordinator item for mp-home. Every 首页-reachable MP page has a row, so this run took the mp-home rows of the planning audit (`audit/1128-plan` home domain): H-01c+ (我的地盘 rail) stays kept by owner request (row 7 above); H-02a 继续探索 card is not rendered in the MP wxml either (#29), so no section is added (OWNER RULE). Level B (Crafted).

| MP page → native view | Difference | Fixed / not |
|---|---|---|
| `pages/search2/result` ← `utils/discover-search.js:221` (sends `/api/club/list` for every viewer; BE `ApiClubController` `club/list` is `@Anonymous`, guest projection) → `Core/SearchMapService.swift` `clubRows`, `App/GlobalSearchLinksAndTemplates.swift` `clubRows` | Plan audit H-05e+: both search aggregates threw `.unauthorized` for guests before sending, so a guest saw no 俱乐部 results and a 登录后查看 gate the MP does not have. The Release transport already admits guest `api/club/list` (`AppCompositionRoot` public `reads`, `isPublicTemplateViewer`). | **Fixed** — the guest guard is removed in both; the request shape (JSON `name` / `categoryId`) is unchanged and sends no `Authorization` for guests. A real 401 on any lane still gates that lane only. Tests updated: `SearchMapTests.testGuestSearchesAllFourPublicSourcesLikeTheMP`, `GlobalSearchRetainedResultsTests` (guest 401 gates only 商家; guest 503 still reads clubs), the search design fixture (guests get club rows, no gate) and `SearchMapFlowTests.testGuestSeesClubResultsLikeTheMPWithoutAGate`. |
| H-04b guest `/api/city/nodes` (map search POIs) → `SearchMapService.cityNodes` / `cityNode` | BE permits guest GET with a guest projection; the app refuses before sending. | **Not done** — the Release map transport (`ManualMapReadApproval` / `manualMap` read) is bound to a signed-in selected area; opening it for guests needs a Release-composition test and a simulator pass. |

## Round 3 continue (40) — planning audit H-02b (P21: back into the running game)

Merged `origin/ui/combined-r7` (one `Localizable.xcstrings` conflict: kept every key of both sides, ours in our order). Gates: generate_project OK · scaffold PASS · a11y lint 0 new · contract ratchet new 0 (46/46) · design consistency PASS. Sweep still build 0446d1c4f (covered in continue 36); no open coordinator item for mp-home; the Not done rows above all need a simulator/device or the P2-3d decision; every 首页-reachable MP page has a row (re-listed this run: `pages/index/index.js` targets, `home-action-banner.js` routes, topic / activity-detail / search2 targets → other lanes' pages). So this run took the remaining mp-home rows of the planning audit, H-02b and H-17 (lane area: "P21 mini bar for running sessions"). Level B (Crafted) HUD, system components only.

| MP page → native view | Difference | Fixed / not |
|---|---|---|
| P21 mini bar (app-only pattern; the MP has no cross-tab run bar) → `App/ActiveSessionMiniBar.swift` `ActiveSessionPlayHUD`, `App/QuestLiveActivityCenter.swift`, `App/QuestifyApp.swift` | Plan audit H-02b: expanding a **play** run from the bar opened a summary HUD (clock, 下一站, pause/resume) with no way back into the game screen; only roam expanded into its live screen. | **Fixed** — while the run's coordinator is alive (`QuestLiveActivityCenter.playScope(forKey:)`, the `play:<scope>` key the Live Activity already uses), the HUD's primary is a `.borderedProminent` 回到游戏 / Back to the game `NavigationLink` (`gamecontroller.fill`, id `activeSession.hud.openGame`, hint key) that pushes the same `SessionPlayRuntimeView(.journey(scope))` the topic / activity entries push, inside the expanded cover; pause / resume drops to a full-width `.bordered` secondary (one primary, P3). The game host marker then hides the bar as before. No coordinator → HUD unchanged (pause / resume stays the primary). Strings en + zh-Hans in the catalog and `docs/port/strings/mp-home-r3.json`. |
| 首页 更多玩法 menu → 动态 (`App/SessionHomeFeedView.swift` `homeMoreMenuContent`; the MP `pages/index/index.wxml` has no square entry, `pages/square` is a subpackage reached from posts) | Plan audit H-17: the 动态 item pushed `SessionSquareBrowserView` even when the owner-bound community gate is closed, where it can only show 社区暂未开放 — a dead entry. | **Fixed** — the item shows only after `session.squareReader.communityFeatures().read == true` for the current reader scope (`.task(id: squareReader.scope)`, the same gate the square page reads); closed, unread or failed → no item (P27: render nothing while gated). Identifier `homeFeed.openSquare` kept once (`tools/tests/test_home_composition.py`). Removing the app-only entry outright stays a coordinator call (mp-activity owns `pages/square`). |

## Round 3 continue (41) — planning audit H-02a (unused 继续探索 reads on 首页)

Merged `origin/ui/combined-r7` (clean). Gates: generate_project OK · scaffold PASS · a11y lint 0 new · contract ratchet new 0 (46/46) · design consistency PASS. Sweep still build 0446d1c4f (covered in continue 36); no open coordinator item for mp-home; the Not done rows above all need a simulator/device or the P2-3d decision. Level B (Crafted).

| MP page → native | Difference | Result |
|---|---|---|
| `pages/index/index.wxml` (no 继续探索 card, #29 "wxml 未渲染") → `App/SessionHomeFeedView.swift` | Plan audit H-02a: 首页 still ran the signed-in `registration/my-joined` + paused-run reads on every load, on every journey-reader scope change and on every pop back to the root, although `HomeFeedView` draws no continuation card — two reads per home load for nothing. | **Fixed** — the `.task(id: playerJourneyReader.scope)` and the two `.onChange` reloads are removed; no MP section changes. The today-ticket wallet read stays: it feeds the widget (`QuestWidgetBoardPublisher.nextTicket`). The unreachable continuation plumbing is left in place for a later Swift-compiler cleanup. |

## Round 3 continue (42) — coordinator sweep 11-28 15:50 (build c4e43841a, `sheet-en.jpg`)

Merged `origin/ui/combined-r7` (clean). Gates: generate_project OK · scaffold PASS · a11y lint 0 new · contract ratchet new 0 (46/46) · design consistency PASS. Level B (Crafted).

| MP page → native | Difference | Result |
|---|---|---|
| `pages/index/index` cy-empty `offline` → `App/HomeFeedView.swift` `feedDownState` (`en-d2-home-offline.jpg`) | Retry was a small tinted `.bordered` pill; it is the page's one action. | **Fixed** — `.borderedProminent`, `.controlSize(.regular)`; id `homeFeed.retry.feed` kept. |
| `pages/index/index.wxml:22-31` `v3-hero-action` (poster + `v3-hero-copy` title **inside** the slide; `home-action-banner.js` "横幅标题就是动作") → `App/HomeSearchTabParityViews.swift` `HomeActionBannerSlide`, `Core/HomeSearchTabParity.swift` `ActionBanner.actionTitle(locale:)` (`en-d2-home.jpg`) | The title sat under the black card like a stray caption; no action inside the hero (P34). | **Fixed** — the card now holds the poster (16:10 stage) and, on the stage's black under the art (no scrim), the white headline title + one white capsule action (去报名 / Browse, 去申请 / Apply, 去玩 / Play, 查看 / Open, `arrow.right`). `ViewThatFits` stacks title over action at large Dynamic Type. The whole card stays one button (MP slide tap); the capsule is its label (hidden from VoiceOver, the label stays the title); ids unchanged. |

## Round 3 continue (43) — Next round item 2 (motion and feedback): topic 收藏

Merged `origin/ui/combined-r7` (clean). No K50 `lane-layout` rows exist yet for mp-home (`docs/release/receipts/cursor-k50-p*.md` not present). Sweep still build c4e43841a (15:50 items closed in continue 42). Level B (Crafted).

| MP page → native | Difference | Status |
|---|---|---|
| `pages/topic/index.js` `toggleFav` (optimistic flip, `api/topic/like`, toast on failure) → `App/TopicDetailView.swift` `toggleFavorite`, new `TopicFavoriteHaptics` | The 收藏 toggle (a primary action on a 首页-reachable page) gave no haptic; only the toast. | **Fixed** — `.success` once the like write is sent, `.warning` when it rolls back (rejected / network); the seed read-back plays nothing. Typed `ViewModifier` on two counters (no untyped closures, 03:50 / 04:20 rules); MP behaviour and copy unchanged. |

## Round 3 continue (44) — P41 search no-results

Merged `origin/ui/combined-r7` (clean). Gates: generate_project OK · scaffold PASS · a11y lint 0 new · contract ratchet new 0 (46/46; `test_global_search_category_recovery` hash re-pinned with a one-line reason) · design consistency PASS. No K50 `lane-layout` rows for mp-home yet (`cursor-k50-p*.md` not present). Sweep still build c4e43841a (15:50 items closed in continue 42). Level B (Crafted).

| MP page → native | Difference | Status |
|---|---|---|
| `pages/search2/result/index.wxml:24` `cy-empty` 没有找到 (`sub=""`) → `App/GlobalSearchView.swift` results empty state, new `GlobalSearchEmptyDescription` (`d2-search-empty`) | P41: the no-results state was a lone magnifier + 没有找到 + 刷新 (Instacart's dead end); it did not say what was searched or what to try. | **Fixed** — MP title 没有找到 / Nothing found and the 刷新 action kept; the description now quotes the query (新 key `globalSearch.emptyQuery %@`: 没有找到与“…”相关的结果。 / No results for “…”.) and gives one tip (existing `searchMap.emptyHint`, en + zh-Hans). A category-only search (no keyword) shows the tip alone. One combined VoiceOver element, id `globalSearch.emptyDescription`. No section added or moved (the entry page's chips stay on the entry page). |

## Round 3 continue (45) — P40 permission priming: 首页 city location card

Merged `origin/ui/combined-r7` (fast-forward). No coordinator item for mp-home in the 17:30 sweep (build 2fc0feb24: mp-states / mp-nav sheets; the en "Home + lone house glyph" and search-logo-overlay frames are filed to mp-nav / mp-states there). No K50 `lane-layout` rows for mp-home (`cursor-k50-p*.md` not present). Open Not done rows all need a simulator/device or the P2-3d decision. Level B (Crafted).

| MP page → native | Difference | Status |
|---|---|---|
| `pages/index/index.wxml:74-81` `v3-locprompt` (title · content · 暂不定位 · 同意定位; copy `index.js:1342-1347`) → `App/HomeCityLocationConsentCard.swift` (`d2-home` with consent pending) | P40: the card had two equal-weight buttons and no privacy line; the MP body says the precise location "is sent to 城瘾 … then located automatically", but the native 同意 (continue 31) matches the fix **on the device**, never sends it, and only locates again from the city menu — the copy was untrue for the app. | **Fixed** — MP order and fields kept (title, one sentence, decline, agree). Body rewritten to what the app does (用一次当前位置确定首页城市，之后可在城市菜单里重新定位，不用于附近排序。 / en), new privacy line `homeCityConsent.privacy` with `lock.fill` (位置只在本机匹配城市，不会上传。 / en), 暂不定位 now a quiet `.borderless` "Not now" beside the one `.borderedProminent` 同意定位. Pin `test_card_primes_honestly_with_one_primary_and_a_quiet_not_now`. |

## Round 3 continue (46) — sweep 17:10 (build 2fc0feb24), mp-home `sheet-en.jpg` / `sheet-zh-Hans.jpg`

Merged `origin/ui/combined-r7` (Localizable.xcstrings auto-merged). Gates: generate_project OK · scaffold PASS · a11y lint 0 new · contract ratchet new 0 (46/46) · design consistency PASS. Sheets checked: continue 42 hero (title + action inside) and offline Retry (`.borderedProminent`, regular) are in the build; no K50 `lane-layout` rows for mp-home (no `cursor-k50-p*.md` on any branch). Level B (Crafted).

| MP page → native | Difference | Status |
|---|---|---|
| `pages/search2/index.wxml:62` `g-type1` 类别 → `App/GlobalSearchView.swift:339` section header and `App/SearchMapFilterSheet.swift:37` (`en-d2-search.jpg`) | en heading read **Groups** above the category capsules (Culture / Outdoors / Food …): reads like clubs/teams, not MP 类别. | **Fixed** — `searchMap.categories` en → **Categories** (zh 类别 unchanged) in `Resources/Localizable.xcstrings` and the pinned fragment `docs/search-map-localizations.json`. |

## Round 3 continue (47) — sweep 18:12 (build b954de71c), mp-home `sheet-en.jpg` / `sheet-zh-Hans.jpg`

Rebased onto `origin/mp/r3-home` (continue 46). No coordinator item for mp-home in the 17:30 / 18:30 sections; no K50 `lane-layout` rows for mp-home. Sheets: search footer 没有更多了 + 重新搜索 matches MP `search2/result/index.wxml:85-86`; activity detail, Today card, offline Retry read clean. Open Not done rows all need a simulator/device or the P2-3d decision. Level B (Crafted).

| MP page → native | Difference | Status |
|---|---|---|
| `pages/index/index.wxml:22-31` `v3-hero-action` 和朋友报名活动 → `Core/HomeSearchTabParity.swift` `ActionBanner.title(locale:)` / `actionTitle(locale:)` (`en-d2-home.jpg`) | en only: "Join activities with friends" + "Browse" is a few points wider than the card at default size, so `ViewThatFits` stacked title over action (zh sits on one row); "Browse" also did not say what 去报名 says. | **Fixed** — en title **Join events with friends** (the en UI already says Events for 活动) and action **Sign up** (= 去报名); one row at default size in en like zh, AX sizes still stack. zh unchanged. Test `HomeSearchTabParityTests` updated. |

## Round 3 continue (48) — topic detail 路线 tab empty state

Merged `origin/ui/combined-r7` (clean). Gates: generate_project OK · scaffold PASS · a11y lint 0 new · contract ratchet new 0 (46/46) · design consistency PASS. Sweep still build b954de71c (`sheet-en.jpg` / `sheet-zh-Hans.jpg`, checked in continue 47; continue 46/47 not in it yet). No coordinator item for mp-home in the 17:30 / 18:30 sections; no K50 `lane-layout` rows for mp-home. Every `pages/index/index.js` target has a row, so this run took the next Home-reachable detail block without one: topic detail 路线 (`route-top`). Level B (Crafted).

| MP page → native | Difference | Status |
|---|---|---|
| `pages/topic/index/index.wxml:393-410` `route-top` (cy-route-progress → map / cy-route-sketch → route-note → 参与商家 cy-merchant-cards) → `App/TopicXcxSections.swift` `TopicXcxRouteSection` | Order re-checked: map with progress → 固定路线 / 没有固定路线 + note sentence → (free explore) merchant cards inside the map block → stops. | No change. |
| `pages/topic/index/index.wxml:405-406` `cy-empty` 路线配置中 + cta 浏览其他主题 (`goTopicList`) → same view | The empty route was a bare `.headline` line plus an unstyled row button, not the one empty pattern (OWNER RULE 2, P41). | **Fixed** — `ContentUnavailableView` (`map` symbol, title 路线配置中 / Route being set up) with 浏览其他主题 / Browse other topics as its `.bordered` regular action (shown only when the tab switch is available); ids `topic.route.empty` / `topic.route.browseOthers` kept. |
| `pages/topic/index/index.wxml:426-438` stop card (seq → photo → merchant name else stop name → 地址 → 营业时间 → 到店礼 · …) → same view, stop rows | Native read stop name → 营业时间 → 到店礼 → 地址 and always used the stop name, so a stop hosted by a shop showed the node label instead of the shop the player walks to. | **Fixed** — title = first merchant's name, else the stop name (`TopicXcxRouteSection.stopTitle`); lines now 地址 (Maps link) → 营业时间 → 到店礼 in MP order. Number badge leading and the 56 pt photo trailing kept (native list thumbnail placement); ids unchanged. |
| `pages/topic/index/index.wxml:419` stop list is `wx:if="{{!isExplore}}"` (free explore shows only 没有固定路线 + 参与商家) | Native also lists the stops for free explore, under the 地点 / Places header (earlier R7 decision). | **Not done — needs coordinator check**: removing the free-explore stop list drops content an earlier lane added on purpose; MP shows merchant cards only. |

## Round 3 continue (49) — topic detail 详情 tab order and 场次 capacity line

Rebased onto `origin/mp/r3-home` (continue 48). No coordinator item for mp-home in the brief (last sections 17:30 / 18:30 name other lanes); sweep still build b954de71c; no K50 `lane-layout` rows for mp-home. Next Home-reachable block without a row: topic detail 详情 tab (`pages/topic/index/index.wxml:176-300`). Level B (Crafted).

| MP page → native | Difference | Status |
|---|---|---|
| `pages/topic/index/index.wxml:176-300` 详情 tab (name + subtitle → 参与商家 (free explore) → 开局前准备 → 节点介绍 → 活动内容 → 出发前 → 场次 (free explore) → 参与品牌 → 组队) → `App/TopicDetailView.swift` | Order re-checked: same order; native's 我的游玩记录 row (kept, row 73) sits between 出发前 and 场次. | No change. |
| `pages/topic/index/index.wxml:245` `sess__capacity` 本期可售 N 张 (`index.js` `formatPerkCapacity(perkSellableCapacity)`) → same view, 场次 section | Native decoded `perkSellableCapacity` but never showed it, so a free-explore day did not say how many tickets are on sale this round. | **Fixed** — first row of 场次: 本期可售 N 张 / N tickets on sale this round (plural en, `.subheadline` secondary, monospaced digits, id `topic.session.capacity`); hidden when missing or the unlimited sentinel (≥ Int32.max), negatives read 0 (`TopicDetailView.perkCapacity`, test `TopicPerkCapacityTests`). |

## Round 3 continue (50) — topic detail hero: intro line and 主题徽章 (theme badge)

Merged `origin/ui/combined-r7`. Gates: generate_project OK · scaffold PASS · a11y lint 0 new · contract ratchet new 0 (46/46) · design consistency PASS. Sweep build 5b16a41b8 (`mp-home/sheet-en.jpg`, `sheet-zh-Hans.jpg`) checked: home hero with title + action, offline state with the `.borderedProminent` regular Retry, search, results, activity detail and Today card all read clean; no new coordinator item for mp-home (18:30 section names mp-journey / mp-club); no K50 `lane-layout` rows for mp-home (only `cursor-k50-r*.md` exist). Next Home-reachable block without a row: topic detail hero (`pages/topic/index/index.wxml:90-170`). Level B (Crafted).

| MP page → native | Difference | Status |
|---|---|---|
| `pages/topic/index/index.wxml:90-125` `det1` hero (publisher → title → `hero-desc` heroIntro → CTA · 收藏 · 分享 → 商家暂停营业) → `App/TopicDetailView.swift` first section | With a cover photo, native showed type + title but no `heroIntro` (the 20-character intro, V-23c); only the no-cover branch had it. | **Fixed** — `TopicXcxFacts.heroIntro(subtitle)` under the title in the cover branch (`.body` secondary, one line, three at AX sizes), same as the no-cover branch. |
| same, `hero-by` publisher row above the title | Native shows the publisher row under the title (inside `TopicXcxHero`). | No change — the type eyebrow + title stay the header pair (R7 PL-23 decision); publisher stays the first line after it. |
| `pages/topic/index/index.wxml:152-170` `statbar` first cell `cy-theme-badge` (主题徽章 label over the finish medal; tap → large medal, name or 主题徽章, 走完全部章节获得 / 有效期内去完全部商家获得) → new `App/TopicXcxThemeBadge.swift` (`TopicXcxStatRow`, `TopicXcxThemeBadgeCell`, `TopicXcxThemeBadgeDetail`) | Native decoded `finishMedalName` / `finishMedalImg` but never showed the theme badge; the stat bar started with the facts. | **Fixed** — the stat row leads with the badge cell (label 主题徽章 / Theme badge over the shared `CYBadgeMedal`, the same collection object as the badge wall; `flag.checkered` for city orienteering, `storefront.fill` for free explore), a `Divider`, then up to three fact cells (four alone; `TopicXcxStatBar.maxTiles`). Tap opens a medium/large sheet: big medal, the medal name (or 主题徽章 when the topic has none — never invented), and how it is earned; Done closes. Badge and facts hide together when there are no facts (MP `wx:if="{{statBar.length}}"`). AX sizes stack badge above facts. ids `topic.themeBadge`, `topic.themeBadge.detail`, `topic.themeBadge.close`; 5 new keys en + zh-Hans. Not ported: the gyroscope tilt shine and 倾斜手机看反光 hint (effect on a clean level-B page, OWNER RULE 3); `finishMedalImg` is not drawn (topic images go through `RetainedPublicImageReader`, which is off in this build) — the medal art is seeded from the medal name. Test `TopicThemeBadgeTests`. |
| `pages/topic/index/index.wxml:375` 故事 tab `cy-empty` 路线配置中 + cta 浏览其他主题 (no `chaptersList`) → `App/TopicDetailView.swift` 章节 / 护照 section, new `TopicXcxStoryEmpty` in `App/TopicXcxSections.swift` | With no chapters the 故事 tab showed a bare secondary line (en "Route coming soon"), not the one empty pattern, and no way on; the 路线 tab's same MP state already uses `ContentUnavailableView` (continue 48). | **Fixed** — `ContentUnavailableView` (`book.closed`, title 路线配置中 / Route being set up — same key as the 路线 tab, so en reads the same in both) with 浏览其他主题 / Browse other topics as its `.bordered` regular action (shown only when the root tab switch is available, MP `goTopicList` → 发布/模板 tab); ids `topic.story.empty` / `topic.story.browseOthers`. |

## Round 3 continue (51) — topic detail 查看场次 gate

Merged `origin/ui/combined-r7` (47 commits, clean). Gates: generate_project OK · scaffold PASS · a11y lint 0 new · contract ratchet new 0 (46/46) · design consistency PASS. Sweep build 620ee83b0 (20:16, `mp-home/sheet-en.jpg`, `sheet-zh-Hans.jpg`) checked: home hero with title + action, offline state with the `.borderedProminent` regular Retry, search, results, ended activity detail and Today card read clean in both languages; no new coordinator item for mp-home (sections after 18:30 are K60 notes); no `cursor-k60-a*.md` / K50 `lane-layout` rows for mp-home yet. `docs/mp-pages/pages/index/index.md` (K60-0 spec) re-checked against `HomeFeedView`: every section, state copy (正在更新… / 加载失败 / 暂时没有… / 没有更多了) and target has a row already. Next Home-reachable block without a row: topic detail `topic-audio` 查看场次. Level B (Crafted).

| MP page → native | Difference | Status |
|---|---|---|
| `pages/topic/index/index.wxml:339` `topic-audio` 查看场次 (`is_join == 0 && selfPlay == 1 && activityList.length` → `bmClick` session sheet) → `App/TopicXcxSections.swift` `TopicXcxActionBar` self-play price column | Native puts 查看场次 in the bottom bar (the app has a bar, the MP does not; R7 decision kept) but showed it for every self-play topic, so a topic with no sessions opened an empty session sheet. | **Fixed** — the bar link shows only when `activities` is non-empty (MP gate); id `topic.cta.sessions` and the zoom source unchanged. |
| MP has no separate activity list section; native `topic.activities` section lists `activityList` with links to activity detail | Extra section vs MP. | **Not done — needs coordinator check**: an earlier lane added it as the way into each session's activity detail; removing it drops a navigation path. |

## Round 3 continue (52) — P45 map place card on the 首页 map (searchmap selected pin)

Merged `origin/ui/combined-r7` (clean). Gates: generate_project OK · scaffold PASS · a11y lint 0 new · contract ratchet new 0 (46/46; `test_global_search_category_recovery` hash re-pinned with a one-line reason, `searchMap.place.details` added to `docs/search-map-localizations.json`) · design consistency PASS. Sweep still build 620ee83b0 (covered in continue 51); no new coordinator item for mp-home (20:40 section names mp-activity / mp-mine); no `cursor-k60-a*.md` rows for mp-home yet. New principle P45 (map place card, design-principles 11-28) applies to the 首页 map button → `pages/searchmap`. Level B (Crafted).

| MP page → native | Difference | Status |
|---|---|---|
| `pages/searchmap/index.wxml:125-130` `cy-sheet` selected (actItem → 查看活动详情 primary → 查看关联主题 ghost) → `App/SearchMapExplorerView.swift` `pinDetail` activity branch | Already P45 (cover card, name, one `.borderedProminent` action) since continue 26. | No change. |
| same view, native-only pins: 商家节点 (city POI), 附近 nodes, public map layers (MP draws activity pins only) | Text-only selections: a plain label button with the name and a subheadline, no photo, no fact line, no primary action (P45 "no text-only pin sheet"). | **Fixed** — 商家节点: the same `QuestifyImageEntityCard` as the list (photo first, name, template/merchant subtitle, 商家节点 kind + distance) then one `.borderedProminent` 查看详情 / View details; 附近: name headline, the list's fact line (distance · address), one `.borderedProminent` 查看详情 link; public layer: name with its kind symbol, one `.borderedProminent` 查看详情 (id `searchMap.selected.publicLayer.*` kept, VoiceOver label adds the name). New ids `searchMap.selected.city.*` / `.cityDetail.*` / `.nearby.*`; key `searchMap.place.details` en + zh-Hans. Not done here: moving the card into a `.presentationDetents` sheet over a full-screen map and the dotted walking line (needs the map-first restructure, simulator run). |

## Round 3 continue (53) — K50-P01 lane-layout rows for 首页

Fast-forwarded to `origin/ui/combined-r7` 8dd98efc6. Gates: generate_project OK · scaffold PASS · a11y lint 0 new · contract ratchet new 0 (46/46) · design consistency PASS. Sweep 21:30 (build 8dccab524, `mp-home` zh): the hero, offline 重试 and search items are all marked closed; no new mp-home item. `cursor-k60-a*.md`: none yet. `cursor-k50-p01.md` Lane-layout lists three `pages/index/index` rows, taken here. Level B (Crafted).

| MP page → native | Difference | Status |
|---|---|---|
| `pages/index/index.wxml:212-223` `v2-fcard` (cover, then `v2-fcard-l` on the bottom gradient: `feedTypeLabel` eyebrow → name → ≤2 `feedTags`; owner 10-28 "名字一行压在底部渐变上") → `App/HomeFeedView.swift` `HomeFeedCard`, `App/QuestifyImageEntityCard.swift` | The name already sat on the scrim, but the 城市定向 / 自由探索 eyebrow was drawn above the card and the category tags below it, so the card read as three loose pieces. | **Fixed** — new `QuestifyImageEntityCard.eyebrow(_:)` (default nil, other callers unchanged) draws the eyebrow over the title inside the scrim; the tags go in the card's details as one footnote line `A · B` (id `homeFeed.stream.tags`). MP order eyebrow → title → tags, then `v2-status` 价格 / 时间 / 地点 unchanged. The unused side-by-side tag layout is removed. |
| `pages/index/index.wxml:97-131` `v3-reco-card` (编辑精选; mask + body over the cover) → `HomeFeedShelfLockup` | K50-P01: "cover, then the title under it". | **Not changed** — content and MP order (club → tags → title → meta) already match (continue 11); the lockup under the cover is the P-019 App Store shelf decision under OWNER RULE 2 (look = native). Coordinator call if the owner wants the overlay here too. |
| `pages/index/index.wxml:132-160` `sec-nearby` (comment says 双列竖卡, but the markup is a `scroll-x` rail of `v3-nearby-card`s) → horizontal shelf | K50-P01: "two-column vertical cards". | **No change** — the MP renders a horizontal rail too; native shelf matches. |

## Round 3 continue (54) — search results: club lane denied (403)

Merged `origin/ui/combined-r7` (clean; adds `docs/mp-pages/`). Sweep 21:30 (build 8dccab524, `mp-home/sheet-zh-Hans.jpg`, `sheet-en.jpg`): nothing open for mp-home. The offline 重试 is already `.borderedProminent` at `.regular`, and `wave-today-club` is a single-card fixture for recording the press wave, not a screen, so the space under it is expected. K50 `lane-layout` rows in p02/p03 are activity/play pages that were left as they are, so there is nothing for this lane. No `cursor-k60-a*.md` yet. Re-checked `docs/mp-pages/pages/index`, `search2/index`, `search2/result`, `topic/catalog` (redirect stub, no content) and `topic/pricing` (mp-publish) against the native screens. One difference found. Level B (Crafted). Gates: generate_project OK · scaffold PASS · a11y lint 0 new · contract ratchet new 0 (46/46; `test_global_search_category_recovery` view, `SearchMapService` and `SearchMapContracts` hashes re-pinned with a one-line reason, forward `contract()` still `[]`) · design consistency PASS.

| MP page → native | Difference | Status |
|---|---|---|
| `pages/search2/result/index.wxml:18` `cy-inline-error` `clubSearchDenied` (`index.js:190-192`: club lane 403 → 俱乐部 empty + 当前身份不能搜索俱乐部; the other lanes still list) → `App/GlobalSearchLinksAndTemplates.swift` `search`, `Core/SearchMapService.swift` `search`, `Core/SearchMapContracts.swift` `GlobalSearchResults`, `App/GlobalSearchView.swift` status section | Native rethrew any 403, so a role that may not search clubs lost every result and saw the whole-page search error. | **Fixed** — new `GlobalSearchResults.deniedKinds` (default `[]`). The club lane maps 403 (HTTP or business code) to an empty lane plus `.club` denied. Topics, activities and shops still list. Other lanes keep rethrowing 403, as before. The results status section shows one secondary footnote `Label` 当前身份不能搜索俱乐部 / Your current role can't search clubs (`person.crop.circle.badge.xmark`, id `globalSearch.clubDenied`). A denied lane never becomes the 俱乐部 chip's 没有找到 empty state (`showsEmptyState`). The all-results empty state still follows the MP (it shows next to the line). Key `globalSearch.clubDenied` en + zh-Hans in the catalog and `docs/port/strings/mp-home-r3.json`. Test `SearchMapTests.testClubForbiddenEmptiesOnlyTheClubLaneLikeTheMP`. |

## Round 3 continue (55) — sweep 22:13 (build c6cb00e69), mp-home `sheet-zh-Hans.jpg` / `sheet-en.jpg`

Rebased onto `origin/mp/r3-home`, merged `origin/ui/combined-r7` (one conflict in another lane's file, `mp-mine-r3.md`; took combined-r7's side). No coordinator item for mp-home in the 22:30 section. There are no `cursor-k60-a*.md` `lane-layout` rows yet. Sheets: d2-home (hero with 去报名 / Sign up inside it), offline 重试, search 灯笼 grouped results + 没有更多了 / 重新搜索, d2-search 推荐搜索 / 类别 / 在地图上找, the ended activity detail with its map snippet and 已报名, and wave-today-club all read clean in en + zh-Hans. Level B (Crafted). Receipt only, no code change.

| MP page → native | Difference | Status |
|---|---|---|
| `pages/search2/index.wxml:63-64` 类别 loading `cy-skeleton type="card"` ("结构已知的首屏加载走骨架,不写裸文案") → `App/GlobalSearchView.swift:302` `ProgressView("search.r3.loading.categories")` | The MP draws a skeleton; native draws a labelled spinner. | **No change**: `App/DesignSystem/CYSkeleton.swift` (mp-states r3) makes the labelled system `ProgressView` the one loading pattern on every screen (OWNER RULE 2). A per-page redacted shape would break that. |
| `pages/search2/result` visible copy (没有找到 / 加载更多 / 没有更多了 / 重新搜索 / 没能完成搜索) → `Resources/Localizable.xcstrings` | Checked that every MP string exists. | ✓ all present. |
| Area scan: `docs/mp-pages/pages/index`, `search2/index`, `search2/result`, `searchmap`, `topic/index` | Every Home-reachable page already has rows. `topic/merchant*` and `topic/pricing*` belong to merchant (out of scope) or mp-publish, and `subpackageMember/*` belongs to mp-mine. | Area done. The only open rows need a simulator or device pass, or a coordinator call (free-explore 地点 list, the topic activity section). |

## Round 3 continue (56) — P42 search results loading skeleton

Merged `origin/ui/combined-r7` (clean). Gates: generate_project OK · scaffold PASS · a11y lint 0 new · contract ratchet new 0 (`test_global_search_category_recovery` view hash re-pinned with a one-line reason, forward `contract()` still `[]`) · design consistency PASS. Sweep still build c6cb00e69 (covered in continue 55); no new coordinator item, no `cursor-k60-a*.md` rows. Area pages all have rows, so this run applied P42 (loading = the page's own skeleton) where the 首页 search still used a centred spinner. Level B (Crafted).

| MP page → native | Difference | Status |
|---|---|---|
| `pages/search2/result/index.wxml:20-21` `showSearchSkeleton && !visibleResults.length` → `cy-skeleton type="feed-card" count="3"` → `App/GlobalSearchView.swift` loading section, new `GlobalSearchLoadingSkeleton` | Native showed a centred `ProgressView` (正在搜索…) on every load, also above retained rows; P42 asks for the result rows' own shape. | **Fixed** — first load (no rows for this query yet) draws three redacted result rows (name headline + distance/area subheadline, the P18 text-row shape), no shimmer (Reduce Motion safe), not hittable; VoiceOver reads the P10 words `search.r3.loading.results` once; id `searchMap.loading` kept for the UI tests. A refresh with rows on screen shows no skeleton, only the existing 正在刷新 footnote (MP `!visibleResults.length`). Scope chips, field and title stay live. |

## Round 3 continue (57) — sweep 23:19 (build 6778563ac), `mp-home/sheet-en.jpg` / `sheet-zh-Hans.jpg`

Merged `origin/ui/combined-r7`. Gates: generate_project OK · scaffold PASS · a11y lint 0 new · contract ratchet new 0 (46/46; `test_global_search_category_recovery` view hash re-pinned with a one-line reason) · design consistency PASS. No coordinator item for mp-home in the 22:30 section; no `cursor-k60-a*.md` rows yet. Sheets: d2-home hero + 编辑精选, offline 重试, d2-search, d2-search-results, rep3-activity-detail map snippet and wave-today-club read clean in en + zh-Hans. Level B (Crafted).

| MP page → native | Difference | Status |
|---|---|---|
| `pages/search2/result/index.wxml:85-86` 没有更多了 + 重新搜索 → `App/GlobalSearchView.swift:513` | `en-d2-search-results.jpg`: "No more results" is a `.tertiary` footnote, so it barely shows on the white card (under 4.5:1). | **Fixed**: `.secondary`, the same as every other footnote on the page. Copy, order and the 重新搜索 button are unchanged. |

## Round 3 continue (58) — search result scope chips spacing (sweep 23:19)

Twin run of continue 57 (same sweep, same merge); landed after it. Gates: generate_project OK · scaffold PASS · a11y lint 0 new · contract ratchet new 0 (`test_global_search_category_recovery` view hash re-pinned with a one-line reason) · design consistency PASS. No coordinator item for mp-home after the 21:30 section; no `cursor-k60-a*.md` `lane-layout` rows yet. Sheets: d2-home hero with 去报名 / Sign up inside it, greeting + 上海 / Shanghai, offline 重试, search 灯笼 grouped text rows + 没有更多了 / 重新搜索, d2-search 推荐搜索 / 类别 / 在地图上找, the ended activity with its map snippet, wave-today-club: clean in en + zh-Hans. Level B (Crafted).

| MP page → native | Difference | Status |
|---|---|---|
| `pages/search2/result/index.wxml` result tabs directly above the list → `App/GlobalSearchView.swift` `results(_:)` scope-chip section (`en-d2-search-results.jpg`) | The chip strip has no card background, so the default inset-grouped section gaps left it floating, with a large gap above and below, between 筛选 and the result card. | **Fixed** — the chip section uses `.listSectionSpacing(.compact)` (iOS 17, same as Settings / club detail), so the tabs sit right above the rows. Chips, counts, ids unchanged. |

## Round 3 continue (59) — activity detail 集合点 row tint (sweep 23:19)

Merged `origin/ui/combined-r7` (one `Localizable.xcstrings` conflict: the HEAD hunk was empty, took combined-r7's keys; `mp-mine-r3.md` conflict in another lane's file, took combined-r7's side). Sweep still build 6778563ac (covered in continues 57/58); no coordinator item for mp-home after the 21:30 section (22:30 / 23:40 name mp-club, mp-journey, a11y-dt); `cursor-k50-p03.md` `lane-layout` rows are `pages/activity/*` (mp-activity's area); no `cursor-k60-a*.md`. Level B (Crafted).

| MP page → native | Difference | Status |
|---|---|---|
| `scene-play-activity-detail/index.wxml:34` 集合点 (`openLocation`) → `App/ActivityDetailView.swift` `ActivityDetailMetaSection` (`zh-Hans-rep3-activity-detail.jpg`) | The list button tinted the whole row: the 集合点 label and its icon were blue while 分类 / 已报名 above and below are primary text with a secondary icon, so one fact row read like a different component. | **Fixed** — `.buttonStyle(.plain)` with a full-row `contentShape`; the label + icon now match the other facts and only the place value carries the tint (the link affordance, like a Contacts address). Unconfirmed / map-only values stay `.secondary`. Same Maps action, hint and id; MP content and order unchanged. |

## Round 3 continue (60) — sweep 00:14 (build beb1e5567), `mp-home/sheet-en.jpg` / `sheet-zh-Hans.jpg`; 00:30 Home hero note

Merged `origin/ui/combined-r7` (clean). Sheets: offline 重试, search 灯笼 grouped rows + 没有更多了 / 重新搜索, d2-search 推荐搜索 / 类别 / 在地图上找, the ended activity with its map snippet and 集合点 row, wave-today-club: clean in en + zh-Hans. The 00:30 sweep files "signed-in Mia still sees the Join events with friends · Sign up hero" to mp-states; it is the 首页 banner (this lane's page), so it is answered here from the MP. Level B (Crafted).

| MP page → native | Difference | Status |
|---|---|---|
| `pages/index/index.wxml:18-31` `sec-hero` swiper, `utils/index/home-action-banner.js` (和朋友报名活动 → `/pages/activity/list/index`, built for every visitor; no signed-in branch) → `Core/HomeSearchTabParity.swift` `ActionBanner.actionTitle`, `App/HomeSearchTabParityViews.swift` `heroBanner` (`en-d2-home.jpg`) | The banner is not an account sign-up: the MP shows it to everyone and it opens the event list. The en action label "Sign up" made it read as one, so a signed-in player looked like they were being asked to create an account. Hiding the slide for signed-in players would drop an MP section (OWNER RULE). | **Fixed** — en action reads **Browse events** (zh 去报名 unchanged; title "Join events with friends" unchanged). Slide order, route and ids kept. Test `HomeSearchTabParityTests.testActivityBannerActionReadsAsBrowsingEventsInEnglish`. |

## Round 3 continue (61) — 首页 stream skeleton (P42) (sweep 00:14, build beb1e5567)

Twin of continue 60 (same sweep); rebased onto it. Gates: generate_project OK · scaffold PASS · a11y lint 0 new · contract ratchet new 0 (46/46) · design consistency PASS. Sweep 00:14 (build beb1e5567, `mp-home/sheet-zh-Hans.jpg`, `sheet-en.jpg`) predates continue 59; d2-home, offline 重试, d2-search, search 灯笼 rows + 没有更多了 / 重新搜索, the ended activity with its map snippet and wave-today-club read clean. No coordinator item for mp-home after the 21:30 section (00:30 names mp-club / mp-states; the Home hero item is answered in continue 60). Area pages all have rows, so this run took the "Next round" items 2 (feedback) and 3 (states, P42) on `pages/index`. Level B (Crafted).

| MP page → native | Difference | Status |
|---|---|---|
| `pages/index/index.wxml` feed tabs 主题 / 活动 → `App/HomeFeedView.swift` `streamSection` picker | No selection haptic, unlike the search scope chips. | **Not changed (by contract)** — `test_native_design_motion` keeps `HomeFeedView` free of `sensoryFeedback` (content animation is local, no refresh-success haptic); left as it is. |
| `pages/index/index.wxml` stream first-page loading → `HomeFeedView` `streamSection` loading branch | A centred `ProgressView` 正在加载… under the tabs (P42: loading is the page's own skeleton). | **Fixed** — new `HomeFeedStreamSkeleton`: two redacted stream cards (cover in `.fill.tertiary` at the card's height and `CYRadius.hero`, title, price · time line), no shimmer (Reduce Motion safe), hit-testing off, VoiceOver reads 正在加载 / Loading (`homeFeed.loading`), id `homeFeed.stream.loading` kept. Same branch order (loading before empty). `test_k40_ada_behaviour` assertion re-pinned from the spinner to the skeleton with a one-line reason. |

## Round 3 continue (62) — K50 `pages/searchmap/index` (re-plan 00:40) + P42 results sheet

Merged `origin/ui/combined-r7`. Gates: generate_project OK · scaffold PASS · a11y lint 0 new · contract ratchet new 0 (46/46) · design consistency PASS. Sweep 00:55 (build 7261f0bc4, `mp-home/sheet-zh-Hans.jpg`, `sheet-en.jpg`): d2-home, offline 重试, search 灯笼 rows, d2-search, the ended activity with its map snippet and wave-today-club read clean; the build predates continue 60, so en still shows "Sign up" (fixed there; the 00:55 en-layout rename is already done on this branch as "Browse events"). Per the 00:40 re-plan this lane owns K50 for its pages; `pages/searchmap/index` had no K50 row. Level B (Crafted).

| MP page → native | Difference | Status |
|---|---|---|
| K50 `pages/searchmap/index` (`docs/mp-pages/pages/searchmap/index.md`) → `App/SearchMapExplorerView.swift`, `SearchMapResultsCapsule.swift`, `SearchMapFilterSheet.swift` | Sections: result capsule (four states, stays when location fails), 全部结果 sheet, selected-marker card (查看活动详情 / 查看关联主题), 筛选 (商家发现 → 日期 今天/明天/选择日期 → 价格 最低/最高区间 → 排序 最近 → 重置 / 搜索): all present in MP order. States: 活动加载失败, 这一带还没有活动, 正在更新商家节点… / 正在更新地图结果…, 这次刷新没有成功, 更多活动加载失败 + retry, 加载更多, no-coordinate tip: all present. Card fields name / kind / 分类 / 关联主题路线 / address / start / end present. Remaining gap is the known map-first layout (Not done, simulator). | **K50: done** (layout gap stays in Not done) |
| `pages/searchmap` 全部结果 sheet `listState === 'loading'` → `SearchMapAllResultsSheet` | A centred `ProgressView` 正在加载地图结果… (P42: loading is the page's own skeleton). | **Fixed** — new `SearchMapResultsSkeleton`: two redacted result cards (cover in `.fill.tertiary`, `CYRadius.hero`, name headline, kind/place and time lines), no shimmer, not hittable, VoiceOver reads `search.r3.loading.map` once, id `searchMap.w208.sheet.loading`. Branch order unchanged (refreshing nodes → loading → error → empty). |

## Round 3 continue (63) — K50 `pages/search2/index`

Rebased onto `origin/mp/r3-home` and merged `origin/ui/combined-r7`. No coordinator item for mp-home after the 00:55 section (01:30 names mp-activity / mp-nav). Per the 00:40 re-plan, the next area page without a K50 row is `pages/search2/index`. Level B (Crafted).

| MP page → native | Differences | Status |
|---|---|---|
| K50 `pages/search2/index` (`docs/mp-pages/pages/search2/index.md`) → `App/GlobalSearchView.swift` suggestions + `SearchMapFilterSheet.swift` | Sections in MP order: 搜索 field + 筛选 → 搜索历史 with 清空 (local only) → 推荐搜索 chips → 类别 (loading / 类别加载失败 + retry / list, hidden when empty) → map entry; 筛选 sheet: 日期 今天 / 明天 / 选择日期 → 价格 最低 / 最高区间 → 排序 最近 → 重置 / 搜索. Targets `search2/result` and `searchmap` present. Gap: MP §3.12 says the 类别 first load is a skeleton, "no bare loading text"; native showed a `ProgressView` with 正在加载类别. | **Fixed** — `categorySkeleton`: four redacted capsules in the same wrapping row (column at AX sizes), `.fill.tertiary`, no shimmer, not hittable; VoiceOver reads the P10 loading words once; id `globalSearch.category.loading` kept. **K50: done.** |
| K50 `pages/search2/result/index` (`docs/mp-pages/pages/search2/result/index.md`) → `App/GlobalSearchView.swift` results, `App/SocialRoamMounts.swift` `UnifiedSearchEntry`, `Core/MapSearchPlayerService.swift` | States present: clubSearchDenied line, first-load skeleton (continue 56), 没有找到 + 重新搜索, 没能完成搜索, results, 加载更多 / 没有更多了, unified retry. Gap: the unified rows' second line was `typeLabels` (主题 / 活动 / 帖文) plus the MP fallback detail (公开帖文 / 城市主题 / 关联主题节点 / 活动地点待公布), all hard-coded Chinese, so the en UI showed "主题 · 城市主题". | **Fixed** — `SearchItem.fallbackKey` (default nil) marks MP fallback copy; the service keeps the zh `detail` for contracts. The row reads `searchMap.unified.row` = type · detail through `appLocalized` with the view locale; keys `searchMap.unified.type.*` and `searchMap.unified.fallback.*` en + zh-Hans in the catalog and `docs/port/strings/mp-home-r3.json`. Server text (addressName / description / address) still shows verbatim. Test `PlayerCapabilityRoutesTests` unified search (fallback keys per branch, nil when the server sends a place). Topic cover / tags on unified rows stay text-only (P18, coordinator 21:20 sweep: "search results as text rows"). **K50: done.** |

## Round 3 continue (64) — K50 `pages/index/index`; sweep 01:51 (build d70797fe2) `mp-home/sheet-zh-Hans.jpg`

Merged `origin/ui/combined-r7` (one `Localizable.xcstrings` conflict: kept every key of both sides, theirs in their order plus our 8 keys). Gates: generate_project OK · scaffold PASS · a11y lint 0 new · contract ratchet new 0 (46/46; `test_global_search_category_recovery` view hash re-pinned with a one-line reason) · design consistency PASS. No coordinator item for mp-home after the 00:55 section. Level B (Crafted).

| MP page → native | Differences | Status |
|---|---|---|
| K50 `pages/index/index` (`docs/mp-pages/pages/index/index.md`) → `App/HomeFeedView.swift`, `App/HomeSearchTabParityViews.swift`, `App/HomeCityLocationConsentCard.swift` | Sections in MP order under the large 首页 title (OWNER RULE 2): banner swiper + dots → greeting / 玩家 · city (guests keep the city row, 20-city menu + 使用当前位置) with the avatar → 我的 → location consent card → 编辑精选 (+ 参加条件以详情为准, Beta 试玩 row, 正在更新编辑精选…) → 附近活动 (进行中, distance) → 即将上线 (place ‖ time, 即将开始) → feed tabs (eyebrow → name on the scrim → tags, 价格/时间/地点, 地点 opens Maps = `onAddressTap`). States: per-rail 加载失败 + 重试 separate from empty, 主题/活动列表 vs 更多主题/活动 加载失败 (`mpfresh.home.streamFailed.*.first/.more`), 暂时没有主题/活动, 正在加载更多, · 没有更多了 ·, skeleton first load. `scan-entry` / `setInviter` launch params belong to mp-nav (deep links). No gap found. | **K50: done** |
| K50 `pages/topic/index` (`docs/mp-pages/pages/topic/index/index.md`) → `App/TopicDetailView.swift`, `App/TopicXcxSections.swift`, `App/TopicChapterCardsSection.swift`, `App/PlayRuntimeGapViews.swift` `PlayTopicPrepSection`, `App/TopicSelfPlaySheet.swift` | Checked every spec copy line and action against the native page: hero intro + 查看场次 gate (continues 50–51), owner-only Beta 转正 and 移交给俱乐部 (`isOwner`, `TopicDetailView.swift:284-286`), 商家暂停营业，暂不可报名, 节点介绍 chapter cards, 活动内容, 出发前 (自玩门票 row), 场次 + 场次内自由顺序，不带队, 参与品牌, 组队 / 查看本场全部队伍, 评价 (empty card is the write entry, continue 15), 人物, paywall 立即解锁 / 已购？去票夹, 参与商家, 开局前准备 + 可玩时段 + 开始游玩 with the safety line (joined viewers only), 路线配置中 empty tabs (continue 48), self-play sheet 合计. Open items stay the two coordinator checks already listed (free-explore stop list, native `topic.activities` section). | **K50: done** (coordinator checks stay in Not done) |
| sweep `zh-Hans-d2-search.jpg` (MP `search2/index` §3.12) → `App/GlobalSearchView.swift` | The frame was taken during the launch fade, before the scene was active: the 类别 read had not started (`.idle`), so the whole 类别 section was missing (en, taken later, shows it) and pops in once loaded. | **Fixed** — `categoryPending` (loading, or configured + idle + nothing yet) shows the four-capsule skeleton until the directory settles; an empty directory still hides the section, failure still shows 类别加载失败 + 重试. Needs a simulator pass (zh + en, AX5). |

## Round 3 continue (65) — sweep 01:51 (build d70797fe2) `mp-home/sheet-en.jpg` / `sheet-zh-Hans.jpg`

Rebased onto `origin/mp/r3-home`, merged `origin/ui/combined-r7` (one `Localizable.xcstrings` conflict, HEAD hunk empty: took combined-r7's keys; all 29 `mp-home-r3.json` keys still in the catalog). No coordinator item for mp-home after the 00:55 section (01:30 / 02:15 name mp-activity, mp-nav, mp-mine, mp-journey); no `k60-states-r3.md` yet (`mp/r3-k60-states` not pushed). K50: every `pages/index`, `search2`, `searchmap`, `topic/index` page has a row here; `activity/*` is mp-activity's / Cursor p02, `topic/catalog` is mp-publish's (redirect stub). Sheets: d2-home hero with 去报名 / Find events, greeting, 编辑精选, search rows + chips, d2-search with 类别 in zh now, ended activity, wave-today-club read clean. Level B (Crafted).

| MP page → native | Difference | Status |
|---|---|---|
| `pages/index/index` cy-empty kind `offline` → `App/HomeFeedView.swift` `feedDownState` (`en-d2-home-offline.jpg`, `zh-Hans-d2-home-offline.jpg`) | 重试 / Retry still draws as a small pill although the state carries `.controlSize(.large)` (ds-consistency run 61): the size set on the `ContentUnavailableView` does not reach its action inside the List row. | **Fixed** — the button carries `.controlSize(.large)` itself (the outer modifier stays for the ds gate). Same id, style, action. |

## Round 3 continue (66) — k60-states `→ home` rows (P42 loading)

Merged `origin/ui/combined-r7` (clean). Gates: generate_project OK · scaffold PASS · a11y lint 0 new · contract ratchet new 0 (46/46; `SearchMapFilterSheet.swift` hash re-pinned in `test_global_search_category_recovery` with a one-line reason) · design consistency PASS. No coordinator item for mp-home after the 00:55 section (01:30 / 02:15 name other lanes). `mp/r3-k60-states` now has `k60-states-r3.md` with two `→ home` rows (matrix rows 1 and 9); both taken. Level B (Crafted).

| MP page → native | Difference | Status |
|---|---|---|
| k60-states row 1: `pages/index/index` loading → `App/HomeFeedView.swift` first read (`:73`) and rail loading (`:182`) | Whole page was a centred `ProgressView("homeFeed.loading")` before the first read matched; each rail's first load was a spinner row. P42: redacted real shapes. | **Fixed** — `HomeFeedPageSkeleton` (banner 4:3 → greeting line → rail title → two shelf cards → two stream cards, MP order, under the live 首页 title) and `HomeFeedRailSkeleton` (two shelf-width cards) replace both spinners. Redacted, no shimmer, hit-testing off, one VoiceOver element 正在加载… / Loading… (`homeFeed.loading`). Needs a simulator pass (en + zh-Hans, AX5, dark). |
| k60-states row 9: `pages/searchmap` filter → `App/SearchMapFilterSheet.swift:50` category directory loading | Spinner row under the 品类 picker. | **Fixed** — a redacted option row (tag glyph + name shape), same id `searchMap.category.loading`, VoiceOver reads the loading words. The results refresh/pagination spinners stay (k60 marks them inline OK). |

## Round 3 continue (67) — topic detail first load (P42); sweep 02:51 (build 8b103a0d8)

Rebased onto `origin/mp/r3-home` (continue 66), merged `origin/ui/combined-r7`. No coordinator item for mp-home after the 00:55 section (01:30 / 02:15 / 03:12 name other lanes). Sweep 02:51 (build 8b103a0d8) `mp-home/sheet-en.jpg` / `sheet-zh-Hans.jpg`: d2-home (hero + Find events / 去报名, greeting, 编辑精选), offline Retry, search, search results (scope chips, kind rows, 没有更多了 · 重新搜索), wave-today-club and rep3-activity-detail read clean; three en frames are the black launch screen (sweep timing, coordinator 03:12). k60-states `→ home` rows 1 and 9 were closed in continue 66; every K50 page in the area (`pages/index`, `search2`, `search2/result`, `searchmap`, `topic/index`) has a row. Re-scan for page loaders on Home-reachable pages not in the k60 matrix: `TopicDetailView` (主题详情, reached from 编辑精选 / feed / search) still drew a centred spinner. Level B (Crafted).

| MP page → native | Difference | Status |
|---|---|---|
| `pages/topic/index` loading (`not hasDetail`) → `App/TopicDetailView.swift` first read | Whole page was a centred `ProgressView("topic.loading")` until the detail read matched the key. P42: the page's own shape. | **Fixed** — `CYSkeleton(variant: .detail, label: "topic.loading")` top-aligned under the inline title (cover → title → fact line → two body lines), redacted, no motion, not hittable, VoiceOver reads 正在读取路线… / Loading routes… once, id `topic.loading`. Failed / not-configured / loaded branches unchanged. |

## Round 3 continue (68) — topic 我的游玩记录 loading (P42)

Merged `origin/ui/combined-r7` into `mp/r3-home`. Gates: generate_project OK · scaffold PASS · a11y lint 0 new · contract ratchet new 0 (46/46) · design consistency PASS. Sweep still build 8b103a0d8 (covered in continue 67); no coordinator item for mp-home after the 00:55 section; k60-states `→ home` rows 1 and 9 closed (continue 66); every K50 page in the area has a row. Re-scan of Home-reachable pages for P42 spinners: topic detail → 我的游玩记录 (`TopicThemeRecordsView`, MP `pages/play` records) still drew centred spinners. `TopicBrowserView` (same spinner) is reached only from `DiscoveryHomeView`, which no tab mounts (fixtures only), so it is left. Level B (Crafted).

| MP page → native | Difference | Status |
|---|---|---|
| `pages/play/index` 我的游玩记录 (records list + per-run card) → `App/TopicThemeRecordsView.swift` `TopicThemeRecordsView` / `TopicThemeCardView` | First page and the run card were centred `ProgressView`s. P42: the page's own shape. | **Fixed** — list first load is `CYSkeleton(variant: .row, label: "topicXcx.records.loading")` (id `topic.records.loading`); run card is `CYSkeleton(variant: .card, label: "topicXcx.records.cardLoading")` (id `topic.records.cardLoading`), both `.listRowBackground(Color.clear)`, redacted, no motion, VoiceOver reads the existing loading words. Failed / empty / loaded branches unchanged. |

## Round 3 continue (69) — search map loaders (P42)

Rebased onto `origin/mp/r3-home` (continue 68). Gates: generate_project OK · scaffold PASS · a11y lint 0 new · contract ratchet new 0 (46/46; `SearchMapExplorerView` hash re-pinned in `test_global_search_category_recovery` with a one-line reason) · design consistency PASS. No coordinator item for mp-home after the 00:55 section (01:30 / 02:15 / 03:12 name other lanes); sweep still build 8b103a0d8 (continue 67); k60-states `→ home` rows closed (continue 66); every K50 page in the area has a row. Re-scan of Home-reachable pages for P42 spinners: the search map's node / merchant detail pages and the explorer's area read still drew spinners. Level B (Crafted).

| MP page → native | Difference | Status |
|---|---|---|
| `pages/searchmap` node detail / merchant detail → `App/SearchMapDetailViews.swift` `SearchMapCityDetailView`, `SearchMapMerchantDetailView` | Whole page was a centred `ProgressView("searchMap.loading")`. | **Fixed** — `CYSkeleton(variant: .detail, label: "searchMap.loading")` top-aligned under the inline title, id `searchMap.loading` (the UI test id). Issue / loaded branches unchanged. |
| `pages/searchmap` area read → `App/SearchMapExplorerView.swift` list loading row | Spinner row with the P10 words (正在查看附近… / map). | **Fixed** — `CYSkeleton(variant: .row)` with the same words as the VoiceOver label, `.listRowBackground(Color.clear)`, id `searchMap.loading` kept. Refresh / pagination inline spinners stay (k60: inline OK). |

## Round 3 continue (70) — P41 search map: zero results with filters on

Merged `origin/ui/combined-r7` (one conflict in `Tests/ContractChecks/test_global_search_category_recovery.py`: kept both re-pin comments, pinned the merged `SearchMapExplorerView.swift`). No coordinator item for mp-home after the 00:55 section (01:30 / 02:15 / 03:12 / 04:50 name other lanes); sweep still build 8b103a0d8 (continue 67); k60-states `→ home` rows closed (continue 66); every K50 page in the area has a row. Re-scan of Home-reachable pages against P41 ("every filtered list with zero items: show the active filters with a Clear filters button"): the search map (首页 map button → `pages/searchmap`) showed only 没有找到匹配的地点 when the 筛选 sheet (category / date / price / city tag-role) had narrowed an area to nothing. The MP has `resetFilter` only inside the filter popup. Level B (Crafted).

| MP page → native | Difference | Status |
|---|---|---|
| `pages/searchmap` 筛选 → empty list (`resetFilter`) → `App/SearchMapExplorerView.swift` `cityContent` empty state | Zero results with active filters was a dead end: the player had to reopen 筛选, tap 重置, then 搜索此区域. | **Fixed** — when category, date, price, city tag or role is set, the `ContentUnavailableView` adds 当前筛选条件下没有结果… / "Nothing here matches your filters…" and one `.bordered` large 清除筛选 / Clear filters (state-action size) (id `searchMap.empty.clearFilters`). It does the same reset as the sheet's 重置 (keyword and sort kept) and re-searches the area once the filter invalidations have run (`.task(id: clearedFiltersRequest)`). No filters → unchanged. Keys `searchMap.clearFilters`, `searchMap.filteredEmpty` en + zh-Hans (catalog + `docs/search-map-localizations.json`). Gates: generate_project OK · scaffold PASS · a11y lint 0 new · contract ratchet new 0 (46/46; `SearchMapExplorerView` re-pinned with a one-line reason) · design consistency PASS (state action size: `.controlSize(.large)`). |

## Round 3 continue (71) — placeholders as data on 首页 shelf and Today cards (OWNER GOAL P0)

Rebased onto `origin/mp/r3-home` (continue 70; already contains `origin/ui/combined-r7`). Gates: generate_project OK · scaffold PASS · a11y lint 0 new · contract ratchet new 0 (46/46) · design consistency PASS · `test_native_design_motion` 13 OK. No coordinator item for mp-home after the 00:55 section (01:30 / 02:15 / 03:12 / 04:50 name other lanes); sweep still build 8b103a0d8; every K50 page in the area has a row (`pages/topic/catalog` is a redirect-only page with no content). Re-scan for "placeholders shown as data" (OWNER GOAL P0 "wrong or missing number"). Level B (Crafted).

| MP page → native | Difference | Status |
|---|---|---|
| `pages/index/index` rail cards (`_buildRecoHero` `metaParts`: only known parts pushed) → `App/HomeFeedView.swift` `HomeFeedShelfCard` | A card with no price read "date · place · —". | **Fixed** — the price part is left out when unknown (never 0, never "—"); a card with nothing known hides the meta line (`HomeFeedShelfLockup` already skips an empty line). `test_native_design_motion` pin updated with a one-line reason. |
| 首页 Today card (native P2 wave) → `HomeFeedView.swift` Today `meta(_:)` / `facts(_:)` | Unknown start time rendered "— · place" and a clock row with "—". | **Fixed** — time row/part only when known; place row alone otherwise; no line at all when neither is known. |

## Round 3 continue (72) — 首页 pull to refresh keeps content in place (OWNER GOAL P0)

On `origin/mp/r3-home` (continue 71; already contains `origin/ui/combined-r7`). Gates: generate_project OK · scaffold PASS · a11y lint 0 new · contract ratchet new 0 (46/46) · design consistency PASS. No coordinator item for mp-home after the 00:55 section (01:30 / 02:15 / 03:12 / 04:50 name other lanes); sweep still build 8b103a0d8; k60-states `→ home` rows closed; every K50 page in the area has a row. Re-scan of Home: localization keys (en + zh-Hans) clean, no Chinese-only literals on player paths, no empty-action buttons, activity detail's two host-cancel sheets sit on exclusive layouts. Level B (Crafted).

| MP page → native | Difference | Status |
|---|---|---|
| `pages/index/index` `onPullDownRefresh` (rails keep their cards, `正在更新…`) → `App/HomeFeedModel.swift` `reload` | Pull to refresh called `invalidate()`: every rail and the stream emptied, the page flashed back to skeletons and the scroll position jumped; the per-rail 正在更新… line (which needs loaded items) could never show. | **Fixed** — `reload` keeps the loaded rails and first page on screen, re-reads the three rails and page 1 under a new generation, and replaces each in place when it lands (`refreshFirstPage` builds a fresh `HomeFeedPagination`). A changed query still starts from an empty stream; a stale viewer still returns without a request (`testNewViewerReloadClearsLoadedRowsBeforeNewResponse`). Scroll pagination waits for the refresh of the same page generation. New test `HomeFeedReturnModelTests.testPullToRefreshKeepsLoadedContentUntilFreshPageLands`. |

## Round 3 continue (73) — 首页 AI card: dead button and AX clipping (OWNER GOAL P0)

On `origin/mp/r3-home` (continue 72). No coordinator item for mp-home after the 00:55 section; sweep still build 8b103a0d8. The `fix/1128c-ai-showcase` branch has not moved since 11-28 13:24, so the Home card is edited here. Level B (Crafted).

| MP page → native | Difference | Status |
|---|---|---|
| `pages/index/index` 编辑精选 head (AI card, owner 11-28 12:25) → `App/HomeAIShowcaseCard.swift` `SessionHomeAIShowcase` | 开始 guide did nothing when the guide branch could not start and no root tab bar was installed (dead button). | **Fixed** — the button is drawn only when `guideAvailable(link:canSwitchTab:)` is true; 用 AI 创作 stays. |
| same, today row (今日 · weather · °C) | One `HStack` of three labels; at AX sizes it clipped. | **Fixed** — `AnyLayout` stacks it vertically at accessibility sizes (same pattern as `ParticipationParityViews`). |
| same, nearby NPC row | 和 {name} 聊聊 sat trailing beside the text and squeezed the name/line in en and at AX sizes. | **Fixed** — the bordered button sits under the NPC line, leading aligned. |

## Round 3 continue (74) — k60-states → home row #168 (Discovery home states)

Merged `origin/ui/combined-r7` (up to date). No coordinator item for mp-home after the 00:55 section; sweep still build 8b103a0d8. k60-states `→ home` rows: #1, #9, #169 closed earlier; #168 taken now. Level B (Crafted).

| MP page → native | Difference | Status |
|---|---|---|
| `pages/index` template home (fixture `discovery`) → `App/DiscoveryHomeView.swift` | Banner and template-home loaders were centred `ProgressView` spinners (P42); the 没有玩法 empty state had no action (P41); a refresh with content showed the spinner above the sections. | **Fixed** — both loaders are `CYSkeleton(variant: .card, label: "discovery.loading")` with `.listRowBackground(Color.clear)`, the template skeleton shows only on first read (no value yet); the empty state gets one secondary `CYStateActionButton` 重试 (`action.retry`, kit size) that re-reads the home. Not-configured state left as is (`RouteUnavailableState` has no `title:` on combined yet, F11). |
| same page → 路线 entry → `App/TopicBrowserView.swift` (MP topic list) | First read was a centred `topic.loading` spinner (P42). | **Fixed** — `CYSkeleton(variant: .feedCard, label: "topic.loading")` (same card shape as the list); the load-more spinner at the end stays (allowed). |

## Round 3 continue (75) — activity list search with no results (P41)

On `origin/mp/r3-home` (continue 74; `ui/combined-r7` already merged). No coordinator item for mp-home after the 00:55 section; sweep still build 8b103a0d8; k60-states `→ home` rows #1, #9, #168, #169 all closed. Every K50 page in the area has a row, so this re-scans Home-reachable pages. Activity detail fact rows checked against `scene-play-activity-detail/index.wxml:34-37`: the MP also shows 「—」 for an unknown 分类 / 集合点, so no change there. Level B (Crafted).

| MP page → native | Difference | Status |
|---|---|---|
| `pages/activity/list/index` (首页 banner 和朋友报名活动) → `App/OfficialEventsBrowserView.swift` | A search with no results showed the title and hint but no way out except clearing the field by hand (P41: no-results needs a next step). | **Fixed** — the search empty state adds one secondary `CYStateActionButton` 清除搜索 / Clear search (`official.list.clearSearch`, en + zh-Hans) that clears the keyword and shows the tab's full list again. Tab empty states (no search) stay title-only as in MP `EMPTY_COPY`. |

## Round 3 continue (76) — activity detail review rows: placeholder as data (OWNER GOAL P0)

On `origin/mp/r3-home` (continue 75; `ui/combined-r7` already merged, up to date). Gates: generate_project OK · scaffold PASS · a11y lint 0 new · contract ratchet new 0 (46/46) · design consistency PASS · `test_activity_reviews` + `test_activity_detail_page_ready` OK. No coordinator item for mp-home after the 00:55 section (01:30 → 04:50 name other lanes); sweep still build 8b103a0d8 (`mp-home/sheet-en.jpg` re-checked: nothing new); k60-states `→ home` rows #1, #9, #168, #169 closed; `cursor-k50-p03.md` lane-layout rows are `pages/activity/*` (mp-activity) and the activity-list title is already 活动列表没能打开. Re-scan of Home-reachable detail pages for "—" shown as data. Level B (Crafted).

| MP page → native | Difference | Status |
|---|---|---|
| `subpackageMember/components/cy/scene-play-activity-detail/index.wxml:113` `activity-comment__stars` (`wx:for="{{item.rating}}"`) → `App/ActivityReviewsSection.swift` `ActivityReviewCard` | A review with no rating printed a bare "—" where the stars go; the MP draws no stars. | **Fixed** — the stars row (id `activity.reviews.rating.N`) is drawn only when the review has a rating; no row otherwise. |
| same, `activity-comment__head` (name · time) | Name and date shared one `HStack`; at AX sizes the name squeezed word by word. | **Fixed** — `AnyLayout` stacks name over date at accessibility sizes (spacer only in the row layout), same pattern as continue 73. |

## Round 3 continue (77) — search map stale selection had no way back (k60-states H1, OWNER GOAL P0)

On `origin/mp/r3-home` (continue 76; `ui/combined-r7` merged, up to date). Gates: generate_project OK · scaffold PASS · a11y lint 0 new · contract ratchet new 0 after the `test_global_search_category_recovery` SearchMapExplorerView re-pin (one-line reason) · design consistency PASS. No coordinator item for mp-home after the 00:55 section (brief last updated 04:50, other lanes); sweep still build 8b103a0d8. k60-states H1 hand-off names `→ home: SearchMapExplorerView:198,227` (`mapLayers.changed`). Level B (Crafted).

| MP page → native | Difference | Status |
|---|---|---|
| `pages/searchmap/index` selected-marker card → 查看活动详情 / 查看关联主题 / public layer 查看详情 → `App/SearchMapExplorerView.swift` both `.navigationDestination` else branches | When the area or reader changed before the push landed, the pushed page was a bare `ContentUnavailableView` (页面内容已变化，请返回后重新打开) with no button: the copy says go back but offers nothing (dead end). | **Fixed** — both branches use `MemberMissingLinkState(title: "mapLayers.changed", identifier: "mapLayers.staleSelection")`: same words and id, the shared `CYStateLayout` with 返回 / Back (`mapLayers.staleSelection.back`) that pops the page. `RouteUnavailableState(title:)` is not on `ui/combined-r7` yet, so the existing state with a title was used. `.relatedTopic` with no topic id cannot be pushed (`openLayerActivity` guard). |

## Round 3 continue (78) — topic session picker: MP session rows (P-18/P-30)

On `origin/mp/r3-home` (continue 77; `ui/combined-r7` merged, up to date). Gates: generate_project OK · scaffold PASS · a11y lint 0 new · contract ratchet new 0 (46/46) · design consistency PASS. No coordinator item for mp-home after the 00:55 section (brief last updated 04:50, other lanes); sweep still build 8b103a0d8; k60-states `→ home` rows #1, #9, #168, #169 and H1 closed. Level B (Crafted).

| MP page → native | Difference | Status |
|---|---|---|
| `pages/topic/components/cy/session-picker/index.js` `sessionRows` / `isWindow` / `singleDayText` (topic 查看场次 sheet) → `Core/TopicSessionSelection.swift` `TopicSessionSelectionResolution`, `App/TopicSessionSelectionView.swift` | Native listed every `activityList` row in server order, including the activity the publisher auto-creates for the whole topic window (starts 00:00, spans days), so players saw a fake "session" next to the real ones, and a multi-day window could make a one-session topic read as 选择场次. | **Fixed** — `sessionRows` drops activities spanning more than 24 h when real sessions exist (keeps it when it is the only row), sorts by start (undated last, ties in server order); `resolve` and the flow snapshot use those rows, so 选择票种 / 选择场次 follows the real count. A remaining window row reads 随时可玩 · 至 12月31日 / "Play any time · until Dec 31" instead of 00:00 start/end lines (key `topic.sessionSelection.anyTime %@` en + zh-Hans, id `topic.sessionSelection.anyTime.N`). Test `TopicSessionSelectionTests.testSessionRowsDropTheTopicWindowAndSortByStart`. Not ported: the MP's in-sheet per-session ticket read + 下一步 · 去结算 footer (native pushes the session's registration sheet, where the ticket is chosen; R7-PC-B1-13). |

## Round 3 continue (79) — search map: VoiceOver never reads "em dash" as a value

On `origin/mp/r3-home` (continue 78; `ui/combined-r7` merged, up to date). Gates: generate_project OK · scaffold PASS · a11y lint 0 new · contract ratchet new 0 after the `test_global_search_category_recovery` SearchMapFilterSheet re-pin (one-line reason) · design consistency PASS. No coordinator item for mp-home after the 00:55 section (brief last updated 04:50, other lanes); sweep still build 8b103a0d8 (`zh-Hans-wave-today-club.jpg`, `zh-Hans-rep3-activity-detail.jpg` re-checked: the faint logo and the faded hero title are the launch fade / `cyHeroTitleRise` caught mid-animation, sweep timing). k60-states `→ home` rows #1, #9, #168, #169 and H1 closed. Level B (Crafted).

| MP page → native view | Difference | Status |
|---|---|---|
| `pages/searchmap/index` offline bar (cached clock) → `App/SearchMapOfflineBanner.swift` `spokenCache`; 筛选 价格 最低 / 最高 → `App/SearchMapFilterSheet.swift` | With no cached clock / an empty price field, the VoiceOver value was the literal "—", read aloud as "em dash" (placeholder as data, OWNER GOAL P0 / a11y). | **Fixed** — the value is empty when unknown (VoiceOver reads the label and hint only; the field's own "text field" trait says it is empty). Visible UI unchanged. |

## Round 3 continue (80) — route preview loading: skeleton, not a spinner (k60-states #262)

On `origin/mp/r3-home` (continue 79; `ui/combined-r7` merged, up to date). Gates: generate_project OK · scaffold PASS · a11y lint 0 new · contract ratchet new 0 (46/46) · design consistency PASS. No coordinator item for mp-home after the 00:55 section (brief last updated 04:50, other lanes); sweep still build 8b103a0d8 (`mp-home/sheet-zh-Hans.jpg`, `sheet-en.jpg`, covered earlier). k60-states `→ home` row #262 was the one still open; #9 (filter 品类) closed in continue 66. Level B (Crafted).

| MP page → native view | Difference | Status |
|---|---|---|
| `pages/searchmap/index` 去这里 / route preview → `App/SearchRoutePreviewView.swift` | While the walking route loaded, the page showed a lone `ProgressView` where the route map and steps go (k60-states #262, P42). | **Fixed** — `CYSkeleton(variant: .mapCard, label: "searchMap.loading")` (id `searchMap.route.loading`): the map-card shape with the loading words for VoiceOver; error (`SearchMapIssue` + retry) and loaded states unchanged. |

## Round 3 continue (81) — topic stat bar: open hours read as a range

On `origin/mp/r3-home` (continue 80; `ui/combined-r7` merged, up to date). Gates: generate_project OK · scaffold PASS · a11y lint 0 new · contract ratchet new 0 (46/46) · design consistency PASS. No coordinator item for mp-home after the 00:55 section (brief last updated 04:50, other lanes); sweep still build 8b103a0d8 (covered earlier). k60-states `→ home` rows #1, #9, #168, #169, #262 and H1 all closed; no new `→ home` rows. Re-scan of Home-reachable pages for bare spinners and "—" as data: none left outside MP-pinned cases (topic duration em dash per `pages/topic/index`). Level B (Crafted).

| MP page → native view | Difference | Status |
|---|---|---|
| `pages/topic/index` stat row 营业时间 → `App/TopicXcxSections.swift` `TopicXcxStatBar` `open` tile | The open-hours tile joined start and end with a hyphen-minus ("09:00-18:00"), which reads as a minus sign and is not a range mark in either language. | **Fixed** — en dash ("09:00–18:00"), the range mark used in zh-Hans and en; label, id `topic.statBar` and layout unchanged. |

## Round 3 continue (82) — area re-scan, nothing new

On `origin/mp/r3-home` (continue 81) with `origin/ui/combined-r7` merged (clean; release notes only). Brief last updated 04:50 (no new mp-home item); sweep still build 8b103a0d8 (`en-d2-search.jpg`, `zh-Hans-rep3-activity-detail.jpg` re-checked). k60-states `→ home` rows #1, #9, #168, #169, #262 and H1 all closed; no new `→ home` rows. OWNER GOAL order re-scan of Home-reachable files (`Home*`, `SessionHome*`, `GlobalSearch*`, `SearchMap*`, `SearchRoute*`, `Topic*`, `E1Activity*`, `ActivityDetailView`): no `.font(.system(size:))` / `.tracking` / `Color(red:)` (the only `UIColor(red:)` is the map overlay stroke in `SearchMapCanvas.swift:112`), no visible debug/fixture text outside fixtures, no empty-action buttons except the two MP-pinned disabled ones (host 取消活动并退款 in Release, sign-up blocked pill with its reason) and an alert cancel. `HomeAIShowcaseCard` is the ai-showcase worker's and is mounted by the host above 编辑精选 (left as is). The activity-detail map snippet in the sweep is MapKit's loading grid caught before first render (sweep timing; the snippet draws one `Marker`). Level B (Crafted). Open rows stay the simulator/device and coordinator-check items below.

## Round 3 continue (83) — topic contact sheet: save failure shows in the sheet

| MP page → native | Difference | Status |
|---|---|---|
| `pages/topic/index` 补全姓名和手机号 popup (before self-play 建单) → `App/TopicDetailView.swift` contact sheet + `saveContactBeforeSelfPlay` | P0: a failed save set the page toast, which draws under the open sheet, so 保存并继续 looked like it did nothing; with no save action the sheet just closed and self-play never opened (dead end). | **Fixed** — the reason shows as a `CYColor.dangerText` footer in the sheet (id `topic.contactSheet.error`): 保存失败，请检查姓名与手机号 / "Save failed. Check name and phone", or 暂时无法保存，请稍后再试 / "Can't save right now. Try again later" when saving isn't available; the sheet stays open. Cleared on each save and when 去填写 reopens it. Success path unchanged (closes, toast, opens self-play). |

On `origin/mp/r3-home` (continue 82) with `origin/ui/combined-r7` merged. Brief last updated 04:50 (no new mp-home item); sweep still build 8b103a0d8; no new k60-states `→ home` rows.

## Round 3 continue (84) — topic 组队 card vs MP `buildTeams`

| MP page → native | Difference | Status |
|---|---|---|
| `pages/topic/index` 组队 (`index.wxml:286-298`, `topic-motion.js buildTeams`, `index.js openTeamLobby`) → `App/TopicTeamsCard.swift`, `Core/NearbyTeamContracts.swift` `NearbyTeam` | P0 wrong data: `/api/team/nearby` sends faces as the comma string `memberAvatarsJoined` (MP `subpackageRoam/utils/map-team.js:80`, L05-146), but `NearbyTeam` read only a `memberAvatars` array, so every team showed one face (roam nearby list too). The row's sub line had only the place; the MP shows `M/D HH:mm · 地点`. The lobby scope was the topic name; the MP passes `主题 · M月D日 HH:mm 场`. | **Fixed** — `NearbyTeam` reads `memberAvatarsJoined` first (trimmed, empties dropped, max 3), the array stays the fallback, and keeps `startDate` (`NearbyServerTime`, absent stays absent). Card sub line = start time (China time, locale format) · place, either part optional; lobby scope = `topic.teams.scope` "%1$@ · %2$@ 场" / "%1$@ · %2$@ session" when the team has a start time, else the topic name. Test `NearbyTeamJoinedFacesTests` (csv faces capped at 3, array fallback, startDate kept / absent). |

On `origin/mp/r3-home` (continue 83) with `origin/ui/combined-r7` merged. Brief last updated 04:50 (no new mp-home item); sweep still build 8b103a0d8; k60-states `→ home` rows all closed. Picked the topic sub-views with no receipt row (`TopicTeamsCard` first). Level B (Crafted).

## Round 3 continue (85) — topic 评价 review rows vs MP `item`

| MP page → native | Difference | Status |
|---|---|---|
| `pages/topic/index` 评价 list item (`index.wxml:318-333`: `item-top` = 昵称 over 时间 with `star-filled × item.rating` trailing, then `item-desc`) → `App/TopicReviewsContent.swift` `TopicReviewCard` | P0 placeholder as data: a review without a rating printed a 「评分 · 评分暂不可用」 row and one without text printed 「评价内容暂不可用」; the MP draws no stars and an empty desc. Layout: native stacked name, date and a 「评分 4 / 5」 label row; the MP puts the stars trailing beside name/time. | **Fixed** — head row = name (headline) over date (footnote, secondary), filled MP stars trailing (one per point, `@ScaledMetric` size, same asset as the average row); AX sizes stack the stars under the name. No rating → no stars element; no text → no desc. VoiceOver: "Rating" + value "4 of 5" (id `topic.reviews.rating.N` kept for rated rows). UI test `testReviewSummaryKeepsServerTotalAcrossDifferentRoutesAndReopen` and `test_topic_reviews.py` pin updated (reason: MP draws no stars without a rating). |

On `origin/mp/r3-home` (continue 84) with `origin/ui/combined-r7` merged. Brief last updated 04:50 (no new mp-home item); sweep still build 8b103a0d8; no new k60-states `→ home` rows. Level B (Crafted).

## Round 3 continue (86) — design review 11-29 Home hero art

`docs/release/design-review-1129.md` (merged from `ui/combined-r7`) names mp-home once: "Home hero art is Memoji placeholders; replace with event photography before App Store screenshots". The posters are the MP's own (`utils/index/home-action-banner.js` poster jpgs → `HomeActionBannerPoster` in `App/HomeSearchTabParityViews.swift`); the repo has no event photography, so this is an owner asset (row below). The twin run's continue 85 already covers the topic review rows (same fix this run made; dropped mine on rebase).

## Round 3 continue (87) — activity detail 票种 card vs MP `ticket`

| MP page → native | Difference | Status |
|---|---|---|
| `subpackageMember/components/cy/scene-play-activity-detail/index.wxml:78-101` 票种 (`ticket__head` name · price → `ticket__meta` 场次时间 · 剩余 · window → `ticket__more` 查看阵容与截止时间 / 收起阵容 → desc, 报名截止, lineup; `index.js:322` opens it only for the one selectable ticket) → `App/ActivityPresentationComponents.swift` `ActivityTicketCard`, new `ActivityTicketRow` in `App/ActivityTicketRegistrantRows.swift`, `App/ActivityDetailView.swift` | Order + missing state: native drew inventory, window and then the session time, and printed nothing for an undated ticket (MP: 场次时间待定). Every ticket showed its description, deadline and full lineup expanded, so a page with several tickets became a long wall; the MP folds them behind 查看阵容与截止时间. | **Fixed** — card meta in MP order: session time (or 场次时间待定 / "Session time to be confirmed") → 剩余 / 已售罄 / 余票待确认 → window line; ids kept. `ActivityTicketRow` adds a system `DisclosureGroup` labelled 查看阵容与截止时间 / 收起阵容 ("Lineup and deadline" / "Hide lineup", id `activity.ticket.more.<id>`) holding description → 报名截止 → 集合点 → lineup (这个票种还没有人报名 when empty). Starts open only when exactly one ticket is on sale and inside its window (`ActivityDetailContentView.onlySelectableTicketID`, MP `onlyTicket`). Presentation file stays stateless (contract test). Pins in `test_activity_design_structure.py` moved with one-line reasons. Level B (Crafted). |

On `origin/mp/r3-home` (continue 86) with `origin/ui/combined-r7` merged. Brief last updated 12:40 (Core-test note for k60 lanes; no mp-home item); sweep still build 8b103a0d8; k60-states `→ home` rows all closed.

## Round 3 continue (88) — activity detail 评价 head vs MP `activity-review-head`

| MP page → native | Difference | Status |
|---|---|---|
| `subpackageMember/components/cy/scene-play-activity-detail/index.wxml:105-117` 评价 (`activity-review-head` = score · N 条评价 with 写评价 trailing → comment list or 还没有评价) → `App/ActivityReviewsSection.swift`, `App/ActivityDetailView.swift` | Order: native drew the score/count rows, then the list or 还没有评价, and only then 写评价 in a separate section after the last review, so on a page with five reviews the write entry sat below them all. | **Fixed** — `ActivityReviewsSection` takes the write row (`writeEntry`) and the 首评积分 note (`footer`) from the host: score → count → 写评价 (id `activity.openReview`, same `canReview` gate) → 还没有评价 / list, and the note is the section footer (id `activity.detail.readOnly`). The city-event list keeps the no-argument init (no write row there). Section file still has no `Button` (contract). Level B (Crafted). |

On `origin/mp/r3-home` (continue 87) with `origin/ui/combined-r7` merged (97 commits; other lanes' Club files and receipts resolved to combined). Brief last updated 12:40 (no new mp-home item); no new k60-states `→ home` rows.

## Round 3 continue (89) — 评价场次 / 评价路线 form vs MP (one 发布评价, no preview sheet)

| MP page → native | Difference | Status |
|---|---|---|
| `subpackageMember/components/cy/scene-play-activity-detail/index.wxml:129-145` 评价场次 form (hint 未参与本次活动的评价不计首评积分 → stars → textarea 写下你的真实体验 → 添加图片 → 评价没有发布 + 重试 → `primary` 发布评价) and `pages/topic/index/index.wxml:457-495` 评价路线 (stars → 请输入您的评价内容... → 添加图片 → 发布评价) → `App/ContextualReviewComposer.swift` | Extra step: native ended with a plain 提交前预览 row that opened a second sheet (rating shown as a bare number) where 提交评价 lived; the MP posts straight from the form. Activity form title was 写评价 (MP 评价场次), the points hint was missing from the form, and the placeholder was 分享真实体验. | **Fixed** — one full-width `.borderedProminent` 发布评价 / "Post review" (`CYBusyLabel`, id `context.review.submit`, disabled until a rating + text and while busy / not submittable) in its own section under the status rows; the nested preview sheet is gone (retry reuses the same publish path, session captured on tap as before). Activity: title 评价场次 / "Rate this session", info hint row first in the rating section (id `context.review.activityHint`), placeholder 写下你的真实体验 / "Write about your real experience". Topic keeps 评价路线 / 请输入您的评价内容…. `context.review.disabled` copy no longer mentions a preview. Level C (form). |

On `origin/mp/r3-home` (continue 88) with `origin/ui/combined-r7` merged (other lanes' Club files and receipts resolved to combined). Brief last updated 12:40 (no new mp-home item); sweep still build 8b103a0d8; no new k60-states `→ home` rows.

## Round 3 continue (90) — topic 确认订单 (self-play checkout) vs MP `self-play-checkout`

| MP page → native | Difference | Status |
|---|---|---|
| `pages/topic/components/cy/self-play-checkout/index.wxml` 确认订单 (主题头 → 单次购买 → 城市通票 → 参与人 → 明细 → 须知; bar: 单独同意 → 合计 · 1 人 + `ck__pay` 支付 (`checkout-view.js:147` payLabel, 处理中… while loading) → `onPay` creates the order) → `App/TopicSelfPlaySheet.swift` | Extra step: the bar button read 通行证订单 / "Pass order" and opened a second sheet (name, phone, price, consent copy, 确认并建单 as plain list buttons) before the order was created; the MP pays from the 确认订单 page. A separate 正在处理已核对的订单… row also duplicated the busy state. | **Fixed** — the bar button is 支付 / "Pay" (`contextSelfPlay.pay`, en + zh-Hans, `CYBusyLabel` while creating, id `contextSelfPlay.review` kept), and it runs `prepare()` then `confirm(review)` directly; the nested preview sheet and the duplicate progress row are gone. Same Core guards (consent recorded before create, fresh price check, operation gate); existing-order 继续支付 review sheet unchanged. Level C (form). |

## Round 3 continue (91) — activity detail 主题路线 row and shop host role vs MP `activity-meta` / `activity-host`

| MP page → native | Difference | Status |
|---|---|---|
| `subpackageMember/components/cy/scene-play-activity-detail/index.wxml:29-38` activity-meta (分类 → 集合点 → 已报名 N 人 → 主题路线 · 查看路线 ›, `goTopic`) → `App/ActivityDetailView.swift` `ActivityDetailMetaSection` | 主题路线 sat in a section of its own under the facts, as a bare "主题路线" link; the MP draws it as the last fact row with 查看路线 as the value. | **Fixed** — the fact section takes `topicRoute` and draws a `NavigationLink` row: `map` label 主题路线 / "Theme route", value 查看路线 / "View route" (`activity.topicRoute.view`, en + zh-Hans), system chevron; id `activity.openTopic` kept (UI tests unchanged). Shown only when the allowed detail names a topic and the host can open topics (`topicRouteDestination`). City-event list (native-r2 flag) unchanged. Pins in `test_activity_registration_parity_w2_06.py` / `test_activity_topic_navigation.py` moved with one-line reasons. |
| same, `index.wxml:46-52` activity-host (主办方 with role 「商家」 when `hostIsShop`) → `App/ActivityPeopleSection.swift` organizer-shop row | The shop row showed the logo and name only; the MP adds the 商家 role line under the name, like the member host's 发起人 · 主理人. | **Fixed** — footnote secondary 商家 / "Shop" (`activity.people.shopRole`) under the shop name, 44 pt minimum row, combined for VoiceOver; id `activity.people.organizerShop` kept. |

On `origin/mp/r3-home` (continue 90) with `origin/ui/combined-r7` merged (one `Localizable.xcstrings` conflict: kept every key of both sides). Brief last updated 15:00 (Core-test compile notes for k60 lanes; no new mp-home item); sweep still build 8b103a0d8; no new k60-states `→ home` rows. Gates: generate_project OK · scaffold PASS · a11y lint 0 new · contract ratchet new 0 (46/46) · design consistency PASS · typography PASS. (`test_merchant_project_workspace_entry` fails the same way without this change: workflow file digest, not this lane.) Level B (Crafted).

## Round 3 continue (92) — 首页 feed empty state icon vs MP `cy-empty` 暂时没有主题 / 暂时没有活动

| MP page → native | Difference | Status |
|---|---|---|
| `pages/index/index.wxml:247,284` `cy-empty` 暂时没有主题 / 暂时没有活动 (no search) → `App/HomeFeedView.swift` stream `ContentUnavailableView` | The empty feed always showed a magnifying glass, which reads as "no search results" when the player never searched. | **Fixed** — the magnifier only after a submitted keyword (with the existing 换个关键词 hint); otherwise `map` for 主题 and `calendar` for 活动. Title, next-step button (other tab) and ids unchanged. |

Area re-scan this run: activity detail (`scene-play-activity-detail` cancelled notice, meta, host, people, 关联玩法模板, 票种, 评价, cancel / 评价场次 forms, action bar) and 首页 (`sec-reco` / `sec-nearby` / `sec-upcoming` / feed load-more, loading-more, no-more) all already have rows and match. MP 即将上线 `item.rating` is not in the activity list payload (`ActivitySummary` has no rating; `index.js` never sets it), so the countdown fallback stays. On `origin/mp/r3-home` (continue 91) with `origin/ui/combined-r7` merged (one `Localizable.xcstrings` conflict: took combined and re-added our two keys `activity.topicRoute.view`, `activity.people.shopRole`). Brief last updated 15:00 (no new mp-home item); sweep still build 8b103a0d8; no new k60-states `→ home` rows. Level B (Crafted).

## Round 3 continue (93) — 首页 stream 价格 row vs MP `money.amount(item.minAmout)` 起

| MP page → native | Difference | Status |
|---|---|---|
| `pages/index/index.wxml:228,265` `v2-status` 价格 `{{money.amount(item.minAmout)}} 起` (`utils/wxs/money.wxs`: an empty amount prints ¥0.0, owner D-119 「金额也写 0」, never a bare ¥ or a dash) → `App/HomeFeedView.swift` `HomeFeedCard.priceRow` + the stream card VoiceOver label | A topic / activity with no `minAmout` read 「价格 —」 (and VoiceOver "price em dash"); the MP shows 「¥0.0 起」 on the same data. | **Fixed** — new `HomeFeedMoney.streamPrice`: the listed amount, else `LocaleDisplay.money(0)` (same currency rule), always shown through `activity.pinned.price` (「¥0 起」 / "From ¥0"); VoiceOver label the same. Rails stay price-free (continue 71, MP rails show no price); the Core `amountState` "—" contract is unchanged (model, not this row). 地点 keeps "—" when unknown (MP leaves the value blank; a dash reads better under the label). |

On `origin/mp/r3-home` (continue 92) with `origin/ui/combined-r7` merged (clean). Brief last updated 15:00 (no new mp-home item); sweep still build 8b103a0d8; no new k60-states `→ home` rows. Level B (Crafted).

## Round 3 continue (94) — k60-states #452 unified search results view states

| MP page → native | Difference | Status |
|---|---|---|
| `pages/search2/result/index` content leg → `App/MapSearchPlayerViews.swift` `UnifiedSearchResultsView` (k60-states #452 `→ home`; mounted by the `cur2-unified-search*` fixtures, the live 首页 search uses `SocialRoamMounts` `UnifiedSearchEntry`) | First load was an empty list, zero results showed nothing, a failed page was a grey sentence with no retry, the row label was hard-coded 主题 / 活动 / 帖文 + MP zh fallback in en, and 加载更多 was a bare button. | **Fixed** — first load `CYSkeleton(variant: .row, label: "searchMap.loading")` (clear row background); zero results `ContentUnavailableView.search(text:)` (id `search.unified.empty`); failure `CYSectionFailure` + 重试 (`action.retry`, ids `search.unified.failed` / `.retry`, rows kept); row = `searchMap.unified.row` type · detail through `appLocalized` with `fallbackKey` (same as `UnifiedSearchEntry`); `CYLoadMoreRow` (id `search.unified.more`). 403 / 503 copy unchanged. |

On `origin/mp/r3-home` (continue 93) with `origin/ui/combined-r7` merged (clean). Brief last updated 15:00 (no new mp-home item); sweep still build 8b103a0d8. Level B (Crafted).

## Round 3 continue (95) — topic self-play "Unlock now" with nothing to sell (release-readiness 14, OWNER GOAL P0/P1)

| MP page → native | Difference | Status |
|---|---|---|
| `pages/topic/index` paywall 解锁完整体验 · price · 立即解锁 · 已购？去票夹 + bar 随时开玩 (`topic/index.wxml:292-296`) → `App/TopicDetailView.swift`, `App/TopicXcxSections.swift` `TopicXcxActionBar`, `App/PlatformConsumerSessionOwner.swift`, `App/AppSession.swift` | `release-readiness-r3.md` item 14 (→ mp-home): no App/Core caller sets `selfPlayExternalCheckoutApproved`, so `topicSelfPlayFlow` is always nil, yet topic detail shows ¥ price + 立即解锁, a 自玩通行证 button under 可玩时段, tappable locked chapters and a prominent 随时开玩 in the bar. Every one opens 通行证购买暂不可用 (a dead end; 2.1 incomplete feature; 3.1.1 risk of a priced unlock for digital story content). | **Fixed** — new `AppSession.topicSelfPlayOnSale` (the build-level half of the flow guard: checkout approval, the four self-play permits, signup document; builds no flow). `SessionTopicDetailView` passes it as `selfPlayOffered`. When false: no 自玩通行证金额 row or 自玩通行证 button, no paywall price or 立即解锁 (the section keeps the lock notice, locked count, detail line and 已购？去票夹), locked chapters do nothing, and the bar shows no price and a secondary 暂未开售 / "Not on sale yet" (`topic.cta.selfPlayNotOnSale`) instead of the buy button; 查看场次 stays. When the owner turns self-play on (StoreKit or approved checkout), everything renders as the MP again with no further change. Fixtures / hosts without the closure keep today's behaviour. Contract test `test_topic_selfplay_not_on_sale.py`. Level B. |

On `origin/mp/r3-home` (continue 94) with `origin/ui/combined-r7` merged (receipt conflicts in other lanes' files: took combined-r7). No new mp-home coordinator item (brief last entry 15:00); sweep still build 8b103a0d8; no open k60-states `→ home` row (batch 15 hands nothing to home).

## Round 3 continue (96) — K50 rows for the Home-reachable pages still without one

On `origin/mp/r3-home` (continue 95) with `origin/ui/combined-r7` merged (receipt conflicts only in other lanes' files: took combined-r7). No new mp-home coordinator item (brief last entry 11-29 15:00); sweep still build 8b103a0d8 (covered); the k60-states `→ home` rows (#1, #9, #168, #169, #262, #452, `mapLayers.changed`) are all closed in code (the two remaining `ProgressView("homeFeed.loadingMore")` are pagination footers, F15 exempt).

| MP page → native | Difference | Status |
|---|---|---|
| K50 `pages/activity/list/index` (`docs/mp-pages/pages/activity/list/index.md`; Home banner 和朋友报名活动) → `App/OfficialEventsBrowserView.swift`, `App/OfficialEventComponents.swift` (`OfficialReadScreen`, `OfficialEventCard`) | Section order search (hidden on 我的) → chip tabs → summary row (我发布的 / 邀约 in the toolbar, OWNER RULE 2) → 我的 sign-in / forbidden states (登录后查看我的活动 / 当前身份不能查看这些活动) → first-load skeleton → 活动列表没能打开 + 重试 → per-tab empty → 正在更新活动列表… line → cards (cover or `cover-route` fallback, title + status badge, subtitle, information-incomplete line, time · city · N 人参与 / —, 全城已点亮 N%). MP `cy-skeleton type="feed-card"` vs native `.card`: `CYSkeletonShapes` draws both variants identically, so no visible gap. | **Done** (no change). |
| K50 `pages/activity/detail/index` | MP page is a deep-link shell (`switchTab /pages/index/index`); content is `scene-play-activity-detail` → `App/ActivityDetailView.swift`, covered in continues 5, 20, 34–37, 87–91. | **Done** (shell). |
| K50 `pages/topic/catalog/index` | MP F14c: city collections are offline; the page only redirects old share cards and renders nothing. Native `MPReviewedPageScreen` opens the topic for a canonical `id`, else 首页. | **Done** (redirect). |
| `subpackageMember/signup` (topic → 票夹) | Owned by mp-mine (`mp-mine-r3.md` rows 203, 423, 576–994). | Skipped (other lane). |
| `App/HomeReturnAndCityDeltaSectionView.swift` (hard-coded zh "W19 / W20" lines) | Not mounted anywhere in `App/` (only `HomeReturnAndCityDeltaSectionViewTests`), so no player can reach it; no P1. | No change. |

## Round 3 continue (97) — 首页 rails: level-B quiet motion (OWNER RULE 3 / OWNER GOAL P2)

On `origin/mp/r3-home` (continue 96) with `origin/ui/combined-r7` merged (receipt conflicts only in other lanes' files: took combined-r7). No new mp-home coordinator item (brief last entry 11-29 15:00); sweep still build 8b103a0d8 (covered); k60-states `→ home` rows all closed; every Home-reachable MP page has a row. Area re-scan: no `.font(.system(size:))`, tracking, raw colours or Han literals in the home/topic/search/activity files; every dynamic key family (`mpfresh.home.sectionFailed.*`, `streamFailed.*`, `topic.availability.*`, `topicXcx.cta.locked.{1,2,7}`, `topicXcx.records.value.*`) has en + zh-Hans.

| MP page → native | Difference | Status |
|---|---|---|
| `pages/index/index.wxml` 编辑精选 / 附近活动 / 即将上线 rails → `App/HomeFeedView.swift` `carouselRail` | Level B (OWNER RULE 3 clarified) asks for `.scrollTransition` fade-scale on cards. The card → detail zoom (`cyHeroSourceInherited`) was there, but the rail cards had no scroll motion, so the three shelves read static. | **Fixed** — each rail card (card + its meta / countdown line) takes the shared `cyScrollReveal()` (`CYMotion.swift`: 0.96 scale / 0.6 opacity until 15 % visible, `.easeOut` quick). Motion spec: trigger = horizontal scroll of a rail → what moves = the card entering / leaving at the rail edge scales 0.96↔1 and fades 0.6↔1 → fixed = title, section headers, the other rails, the stream → timing = `CYMotion.Duration.quick` ease-out → Reduce Motion = no transition (static). MP sections, order and copy unchanged. The vertical stream stays a `List` (helper is ScrollView-only). Level B. |

## Round 3 continue (98) — activity detail 已报名 row: unread count and en plural (OWNER GOAL P0)

| MP page → native | Difference | Status |
|---|---|---|
| `subpackageMember/components/cy/scene-play-activity-detail/index.wxml:37` `已报名 {{registrationCountText \|\| 0}} 人`, `index.js:30-34` `countText` (UI-04 2026-09-18: 人数没取到显示 0,不再显示横杠) → `App/ActivityDetailView.swift` `ActivityDetailMetaSection` | Native showed a bare "—" in the 已报名 row when the detail had no (or an invalid) `registrationCount`: a placeholder shown as data, and against the MP's own rule. In en a single registration read "1 people". | **Fixed** — the row always reads `N 人` / "N people" with an unread count as 0 (`let count = facts.registrationCount ?? 0`, the MP `countText`); `activityParity.header.registeredCount %lld` en is now a plural ("1 person" / "%lld people"), zh unchanged. The pinned bar's "N going" and the people section keep omitting an unread count (MP shows that section only when the roster exists). Contract pin updated with the reason (`test_activity_registration_parity_w2_06.py`: the "—" token → the MP UI-04 line; `?? 0` allowed exactly once; the bilingual check reads plural entries). Level B. |

## Round 3 continue (99) — topic 评价 average stars and route stop photo follow Dynamic Type (OWNER GOAL P0 layout)

On `origin/mp/r3-home` (continue 98) with `origin/ui/combined-r7` merged (receipt conflicts only in other lanes' files: took combined-r7). No new mp-home coordinator item (brief last entry 11-29 15:00); sweep still build 8b103a0d8 (covered); k60-states batches 15–16 hand nothing to home; every Home-reachable MP page has a row; Not done rows are all simulator / device passes. Area re-scan for fixed pixel frames on text-adjacent art in home / topic / search / activity files.

| MP page → native | Difference | Status |
|---|---|---|
| `pages/topic/index/index.wxml:289-293` 评价 average (score → `round(average)` filled stars) → `App/TopicReviewsContent.swift` | The average row drew its stars at a fixed 12 pt while each review row's stars scale (`@ScaledMetric`, continue 85), so at AX sizes the average stars stayed tiny next to large text and the two star rows disagreed. | **Fixed** — `averageStarSize` `@ScaledMetric(relativeTo: .body)` 12; ids unchanged. |
| `pages/topic/index` 路线 / 地点 stop row image (R7-PC-B1-18) → `App/TopicXcxSections.swift` `TopicXcxRouteSection` | Stop photo was a fixed 56 × 56 beside text that grows to AX5. | **Fixed** — `stopImageSide` `@ScaledMetric(relativeTo: .body)` 56, capped at 88 pt so the stop name keeps the row width. |

## Round 3 continue (100) — k60-states #566 information detail unknown state

On `origin/mp/r3-home` (continue 99) with `origin/ui/combined-r7` merged (receipt conflicts only in other lanes' files: took combined-r7). No new mp-home coordinator item (brief last entry 11-29 15:00); sweep still build 8b103a0d8 (covered). k60-states batch 16 hands one new low row to home (#566); everything else `→ home` stays closed. Not done rows are all simulator / device passes.

| MP page → native | Difference | Status |
|---|---|---|
| `infomationdetail` (玩法攻略 → 详情) → `App/SocialGuideViews.swift` information detail, `.unknown` state (k60-states #566 `→ home`, low) | The unknown state was a `ContentUnavailableView` with no action, while its siblings (removed → 返回列表, incomplete link → 返回) both lead back: a dead end. | **Fixed** — same pattern as the incomplete-link state: label + one `.bordered` 返回 (`action.back`, existing key) in `CYStateActions` that dismisses; id unchanged. Level C. |

## Round 3 continue (101) — 玩法攻略 list empty state and missing-link back key

On `origin/mp/r3-home` (continue 100) with `origin/ui/combined-r7` merged (receipt conflict only in `mp-states-r3.md`: took combined-r7). No new mp-home coordinator item (brief last entry 11-29 15:00); sweep still build 8b103a0d8 (covered); k60-states `→ home` rows all closed (#452 continue 94, #566 continue 100). Not done rows are all simulator / device passes.

| MP page → native | Difference | Status |
|---|---|---|
| `subpackageA/pages/infomation` 玩法文档 empty + `infomationdetail` missing-param → `App/SocialGuideViews.swift` | The 暂无玩法说明 empty state drew inside a grouped List cell (white card around the system empty view), unlike every other state on the page; the 链接已失效 state's 返回 borrowed a roam voucher key (`roamSub.w208.voucher.back`). | **Fixed** — `.listRowBackground(Color.clear)` on the docs empty state (brief 03:45 loading/state rule); 返回 uses the shared `action.back` (same text en + zh-Hans). Ids unchanged; guide contract tests OK. Level C. |

## Round 3 continue (102) — route preview: no contradicting "not available" note

On `origin/mp/r3-home` (continue 101) with `origin/ui/combined-r7` merged (conflicts only in other lanes' receipts: took combined-r7). No new mp-home coordinator item (brief last entry 11-29 15:00); sweep still build 8b103a0d8 (covered); k60-states hands nothing new to home (#566 closed in continue 101). OWNER GOAL order: re-scanned home-area views for dead controls, placeholder data and "not available" copy.

| MP page → native | Difference | Status |
|---|---|---|
| `pages/searchmap/index` → 路线预览 (`App/SearchRoutePreviewView.swift`; reached from searchmap node / city node / public-layer store) | The footnote "Live route planning, location tracking and external navigation aren't available right now" showed on every route preview, also under the 步行导航 button and the open-in-Maps button it contradicts (OWNER GOAL P1: copy that says a working feature is missing). Header 已提供的道路路线预览 / "Provided road-route preview" read as engineering copy. | **Fixed** — the note shows only when the page offers neither live walking nor a map-app hand-off (`SearchRoutePreviewView.offersNavigation`, id `searchMap.route.previewOnly`), reworded 仅预览路线，不含实时导航 / "Route preview only, without live navigation."; header 路线详情 / "Route details" (catalog + `docs/search-map-localizations.json`). `walking.previewUnavailable` kept (pinned by `SearchMapFlowTests`). Test `SearchRoutePreviewNoteTests`. Level B. |

## Round 3 continue (103) — 首页 hero carousel: top-aligned slides, swipe restarts autoplay

On `origin/mp/r3-home` (continue 102) with `origin/ui/combined-r7` merged (receipt conflicts only in other lanes' files: took combined-r7). No new mp-home coordinator item (brief last entry 11-29 15:00, k60 Core tests); sweep still build 8b103a0d8 (covered); k60-states `→ home` rows all closed (#452, #566 latest). Not done rows are all simulator / device passes.

| MP page → native view | Difference | Status |
|---|---|---|
| `pages/index/index` `sec-hero` swiper (`autoplay interval="5500"`) → `App/HomeSearchTabParityViews.swift` `heroBanner` | (1) At large Dynamic Type a slide whose title wraps into the stacked layout is taller than the others; the `LazyHStack` centred the shorter slides vertically, so their tops jumped while paging. (2) The autoplay task was keyed only on the banner count, so after a manual swipe the timer could advance the page a moment later (the MP swiper restarts its interval after a touch). | **Fixed** — `LazyHStack(alignment: .top)`; autoplay `.task` keyed on count + current slide, so every page change (manual or auto) restarts the 5.5 s wait. Reduce Motion / VoiceOver pause unchanged; ids unchanged. Level B. Needs a simulator pass at AX5 (en). |

## Round 3 continue (104) — 首页 city picker: visible affordance and current city checked

On `origin/mp/r3-home` (continue 103) with `origin/ui/combined-r7` merged (receipt conflicts only in `mp-roam-r3.md` / `mp-states-r3.md`: took combined-r7). No new mp-home coordinator item (brief last entry 11-29 15:00); sweep still build 8b103a0d8; no new `→ home` rows (mp-states 20:40 run, release-readiness run 17). OWNER GOAL order re-scan of the Home area: every literal localization key in the 首页 / topic / activity / search / guide views exists in its catalog with en + zh-Hans (dynamic families `mpfresh.home.sectionFailed.*`, `topic.availability.*`, `topicXcx.cta.locked.*` 1/2/7, `topicXcx.weekday.*`, `searchMap.kind.*` complete); no `AsyncImage` with a silent spinner, no empty button actions, no `onTapGesture` without a Button in the area; owner-only topic menu items (转正, 移交给俱乐部) are hidden when their action is missing. Fresh look at `sheet-en.jpg`:

| MP page → native | Difference | Status |
|---|---|---|
| `pages/index/index` greeting row city (`cy-dropdown range="{{manualCityOptions}}"`, `onTapHomeCity`) → `App/HomeSearchTabParityViews.swift` `cityControl` | `en-d2-home.jpg`: "Shanghai" with a location arrow reads as plain metadata next to 玩家, so nothing says it opens the 20-city menu, while the 更多玩法 row right under it carries a ⌄; inside the menu the current city was not marked (MP dropdown highlights the selected item). | **Fixed** — trailing `chevron.down` (caption2 bold, hidden from VoiceOver, same as the 更多玩法 chevron) inside the menu label; the menu marks the shown city with the system checkmark (`isCurrentCity`: both spellings go through `cityText`, so a read of "Shanghai" checks 上海 and the reverse; nationwide / empty marks none). Order, 使用当前位置 first, ids and a11y label/value unchanged. Level B. Needs a simulator pass (en + zh-Hans, AX5). |

## Round 3 continue (105) — activity 票种 card: unknown price reads 价格待定

On `origin/mp/r3-home` (continue 104) with `origin/ui/combined-r7` merged (receipt conflict only in `mp-states-r3.md`: took combined-r7). No new mp-home coordinator item (brief last entry 11-29 15:00); sweep still build 8b103a0d8 (covered); no new `→ home` rows. Re-scan of the area for placeholder-as-data: the remaining em dashes are MP-pinned (分类 / 集合点 `|| '—'`, topic duration) or unreachable (guide doc rows are filtered by `isUsable` first); the Chinese-only `HomeReturnAndCityDeltaSectionView` / `TopicLikeAndSquareEvictionSectionView` are unmounted (test-only).

| MP page → native | Difference | Status |
|---|---|---|
| `subpackageMember/components/cy/scene-play-activity-detail/index.js:62` `_priceText` (`price === null ? '价格待定'`) → `App/ActivityPresentationComponents.swift` `ActivityTicketCard.price` | P0 placeholder as data: a ticket the server sent without a price showed a bare "—" in the 票种 card header, while the MP and the registration sheet read 价格待定. | **Fixed**: `E1Money.yuan(...) ?? appLocalized("registration.sheet.priceTBC")` (价格待定 / "Price to be confirmed", the key the registration sheet already uses). 0 stays 免费 / Free; id `activity.ticket.price.<id>` unchanged; pins in `test_activity_design_structure.py` still hold. Level B. Needs a simulator pass (en + zh-Hans, fixture `tickets` ticket 501). |

## Round 3 continue (106) — search map 公共图层 panel: raw keys, engineering copy, dead signed-out line

On `origin/mp/r3-home` (continue 105) with `origin/ui/combined-r7` merged (receipt conflicts only in other lanes' files: took combined-r7). No new mp-home coordinator item (brief last entry 11-29 15:00); sweep still build 8b103a0d8 (covered); no new `→ home` rows. Took the open mp-states note (`mp-states-r3.md:541`) on `MapPublicLayerSectionView`.

| MP page → native | Difference | Status |
|---|---|---|
| `pages/searchmap/index` (no MP base: native-only section reading `POST /api/map/public-layers`, mounted under the results in `App/SearchMapExplorerView.swift:145` whenever the route is shown) → `App/MapPublicLayerSectionView.swift` | OWNER GOAL P0/P1: (1) **raw keys on screen** — the layer chips, per-layer status, item kind and marker chip used `LocalizedStringKey` against the default table, but `mapPublicLayers.source.*` / `.status.*` / `.markerState.*` exist only in `MapPublicLayers.xcstrings`, so players saw `mapPublicLayers.source.store`; `invalidViewport` / `payloadRejected` (shown through `SearchMapIssue`) had the same gap. (2) **engineering copy** — 「GCJ-02 范围 · 仅使用手动选定区域或已确认视口」, 「已保留当前游标与已成功条目」, a 「因缺少权威版本/状态而保留未渲染的条目数」 count row, "Public map layers". (3) **dead line** — signed out (or route off) the panel still drew the header, five toggles and 请先登录后再读取公共地图图层 with no action. | **Fixed** — every panel string reads the `MapPublicLayers` table (`Self.label(_:)`, `CYStatusChip(tableName:)`); `invalidViewport` / `payloadRejected` added to `Localizable` for `SearchMapIssue`. Player copy (en + zh-Hans, both catalogs): 地图上的更多地点 / "More places on the map", 这一带的店铺、主题和故事地点, 显示这一带的地点, 正在加载地点…, 加载更多地点, 这一带的地点都已显示, 部分地点没有加载出来，已显示的会保留。, status 这一带暂无 / 还未加载 / 暂不可用, "Shops", "Roam spots", 可前往, 未发现. Withheld-count diagnostic row removed. Guests / unconfigured: the panel renders nothing (P27, no dead control); the coordinator's gating is unchanged. Ids kept except the removed `mapPublicLayers.notConfigured` / `.signInRequired` / `.withheldCount` (no test pins them). Level B. Needs a simulator pass (signed-in search map en + zh-Hans, AX5). |
| same panel → 故事地点 detail (`App/MapPublicStoryNodeDetailView.swift`, opened from a 剧情节点 row) | OWNER GOAL P1 debug text: under the title every player saw 「node #12 · topic #3 · chapter #4」 (domain ids); a theme or chapter without a name printed "—"; copy read as engineering (剧情节点详情, 节点剧情说明, 关联点位模板, 「该剧情节点或所属章节/主题当前处于锁定、隐藏或撤回状态，无法公开查看。」). | **Fixed** — id line removed (`mapPublicLayers.storyNode.domainIDs` gone, no test pins it); missing theme / chapter names are left out. Copy (MapPublicLayers table, en + zh-Hans): 故事地点 (title, chip, loading), 故事, 关联店铺, 玩法信息 / "How to play", 这个故事地点暂时看不到 · 它可能还没解锁，或已经下线。, 仅供浏览，不会开始游戏或解锁任务。 Level B. Needs a simulator pass. |

## Round 3 continue (107) — search 更多找法 menu: no lat/lng form for players

On `origin/mp/r3-home` (continue 106) with `origin/ui/combined-r7` merged (receipt conflicts only in other lanes' files: took combined-r7; `Localizable.xcstrings` kept both sides' new keys). No new mp-home coordinator item (brief last entry 11-29 15:00, k60 Core tests); sweep still build 8b103a0d8 (covered); k60-states `→ home` rows all closed.

| MP page → native | Difference | Status |
|---|---|---|
| `pages/search2/index` `search-actions__map` (one 在地图上找 entry; no layer page in the MP) → `App/GlobalSearchView.swift` `moreWaysMenu` | OWNER GOAL P1 (debug screen in Release): 更多找法 → 地图图层 / "Map layers" pushed `MapPublicLayerCallerView`, a form asking players to type 最小纬度 / 最大纬度 / 最小经度 / 最大经度, a raw layer list `roam_poi,store,activity` and 数量上限, with a raw failure code chip. No MP page has it, and the same places already show natively under the city search map (`MapPublicLayerSectionView`, continue 106). | **Fixed**: menu item `mapPublic.entry` and the `.layers` route removed from the search screen (menu keeps 附近 and 发现商家). `SessionGlobalSearchView` still builds the caller (pinned by `test_map_public_layer_caller.py`, whose entry pin now asserts the menu item is gone; `test_global_search_category_recovery` view hash re-pinned with a one-line reason); the only other mount, `MapCoreEntryHubView`, is unmounted. Level B. Needs a simulator pass (search → 更多找法 shows two items, en + zh-Hans). |

## Round 3 continue (108) — search map 筛选: 今天 / 明天 checkmark, no raw category id

On `origin/mp/r3-home` (continue 107) with `origin/ui/combined-r7` merged (receipt conflicts only in other lanes' files and one `Localizable.xcstrings` hunk that only reordered keys: took combined-r7). No new mp-home coordinator item (brief last entry 11-29 15:00); sweep still build 8b103a0d8 (covered); k60-states `→ home` rows all closed (#9 / #269 filter loading row fixed in continue 79).

| MP page → native | Difference | Status |
|---|---|---|
| `pages/searchmap/index.wxml:134-218` 筛选 cy-sheet 日期 (今天 / 明天 rows with `cy-icon check` on the active one) → `App/SearchMapFilterSheet.swift` | Tapping 今天 / 明天 filled the dates but the row itself never showed which shortcut was chosen (MP draws a check). | **Fixed**: a trailing tinted `checkmark` on 今天 / 明天 when the draft range is exactly that day (`isPresetSelected` re-derives the preset with the same `SearchMapDateFilterDraft.select`), `.isSelected` trait for VoiceOver; buttons, ids and order unchanged. Level C (Utility form). |
| same sheet, 商家发现 分类 picker | OWNER GOAL P1 (debug text): a selected category missing from a reloaded directory showed as 「分类 #12」 / "Category #12" (raw id). | **Fixed**: the kept tag reads 已选分类 / "Selected category" (new key `searchMap.category.selected`, en + zh-Hans); the selection itself is still kept until the player changes it. `test_global_search_category_recovery` view hash re-pinned with a one-line reason. Needs a simulator pass (en + zh-Hans, AX5). |

## Round 3 continue (109) — topic 移交给俱乐部: 去配置 opens the new topic

On `origin/mp/r3-home` (continue 108) with `origin/ui/combined-r7` merged (receipt conflicts only in `mp-roam-r3.md` / `mp-states-r3.md`: took combined-r7; `Localizable.xcstrings` kept both sides). No new mp-home coordinator item (brief last entry 11-29 15:00); sweep still build 8b103a0d8 (covered); no new `→ home` rows. OWNER GOAL P0 re-scan of the topic page owner actions.

| MP page → native | Difference | Status |
|---|---|---|
| `pages/topic/index/index.js:1420-1460` 移交给俱乐部 (confirm text 「原主题会下架，历史票不受影响」; result modal 已移交 → 去配置 `navigateTo topic/index?id=newTopicId` / 稍后) → `App/TopicDetailView.swift` | OWNER GOAL P0 wrong target: after a transfer, 去配置票种 opened 定价 for the OLD topic (`pricingDestination(value.id)`), which is now off sale; without a pricing destination it only toasted 「已生成新草稿 #123」 (raw id, dead end). The confirm copy said the original draft is kept, while the MP (and backend) take it off sale. | **Fixed**: 去配置 pushes the new topic (`TopicDetailView(id: newTopicID, …)` with the same injected destinations), where the owner configures it as in the MP; 稍后 closes. Confirm message now matches the MP (en: "This topic comes off sale; tickets already sold stay valid."). No test pins the copy; id `topic.transferred.configure` unchanged. Needs a simulator pass (owner fixture, en + zh-Hans). |

## Round 3 continue (110) — topic 移交给俱乐部: one transfer per page, MP empty copy

On `origin/mp/r3-home` (continue 109) with `origin/ui/combined-r7` merged (receipt conflicts only in other lanes' files: took combined-r7; `Localizable.xcstrings` kept both sides; `App/TopicDetailView.swift` conflict on the 已移交 → 去配置 action: kept ours, because MP `topic/index.js:1446-1448` `navigateTo topic/index?id=newTopicId`, while combined-r7 opened 定价 for the old, now off-sale topic). No new mp-home coordinator item (brief last entry 11-29 15:00); sweep still build 8b103a0d8 (covered); no new `→ home` rows. OWNER GOAL P0 re-scan of the topic page owner actions, continued.

| MP page → native | Difference | Status |
|---|---|---|
| `pages/topic/index/index.js:1386-1410` `onTransferToClub` (BL-201: `_transferredToClub` → 「已移交，请到新主题继续配置」; `_clubLookup` blocks double taps; no clubs → 「你还没有可承接的俱乐部」) → `App/TopicDetailView.swift` `loadClubsForTransfer` / `performTopicClubTransfer` | OWNER GOAL P0 (duplicate write): after a successful transfer the 移交给俱乐部 button stayed live, and a second pass through picker + confirm called `transfer-to-club` again, which copies one more draft each time. A tap while the club list was still loading started a second lookup. Empty copy differed from the MP. | **Fixed**: once `transferredTopicID` is set, the entry only toasts 已移交，请到新主题继续配置 / "Already transferred. Continue in the new topic."; lookup and transfer both return early while `popupBusy`; the transfer itself also refuses when a transfer already succeeded. Empty list: 你还没有可承接的俱乐部 / "You don't have a club that can host this yet." No test pins the old copy; ids unchanged. Level C (owner action). Needs a simulator pass (owner fixture, en + zh-Hans). |

## Round 3 continue (111) — combined-r7 TopicDetailView conflict markers (OWNER GOAL P0 build)

On `origin/mp/r3-home` (continue 110) with `origin/ui/combined-r7` 832872ef5 merged (receipt conflicts only in `mp-roam-r3.md` / `mp-states-r3.md`: took combined-r7). No new mp-home coordinator item (brief last entry 11-29 15:00); sweep still build 8b103a0d8 (covered); no new `→ home` rows.

| MP page → native | Difference | Status |
|---|---|---|
| `pages/topic/index/index.js:1446-1448` 已移交 → 去配置 `navigateTo topic/index?id=newTopicId` → `App/TopicDetailView.swift:284-288` | OWNER GOAL P0 (build break): `origin/ui/combined-r7` (merge 764448200 of continue 109) committed raw `<<<<<<< HEAD` / `=======` / `>>>>>>> origin/ui/combined-r7` lines into the 已移交 alert, so the app target does not compile on the integration branch. | **Fixed**: markers removed, kept the MP target (去配置 opens the new topic, not 定价 of the old off-sale topic, continue 109). Coordinator: take `mp/r3-home` for this file when merging. |

## Round 3 continue (112) — merge keeps the BL-201 transfer guard; host-cancel unknown count in zh

On `origin/mp/r3-home` (continue 111) with `origin/ui/combined-r7` merged (receipt conflicts only in other lanes' files: took combined-r7; `App/TopicDetailView.swift` conflicted, see below). No new mp-home coordinator item (brief last entry 11-29 15:00); sweep still build 8b103a0d8 (covered); k60-states `→ home` rows all closed. Area re-scan: every literal key in the home / topic / activity / search / searchmap files has en + zh-Hans in `Resources/Localizable.xcstrings`.

| MP page → native | Difference | Status |
|---|---|---|
| `pages/topic/index/index.js` onTransferToClub (BL-201) → `App/TopicDetailView.swift` `loadClubsForTransfer` / `performTopicClubTransfer` | combined-r7 replaced the 已移交 alert (去配置票种 → 定价 when a pricing destination is injected, else the new topic) and in the same hunk dropped the continue-110 guards: a second 移交给俱乐部 tap copied another draft, and the empty copy went back to 暂无可移交的俱乐部. | **Fixed**: kept combined's alert button; restored the `transferredTopicID` / `popupBusy` guards, the 已移交，请到新主题继续配置 toast and the MP empty copy 你还没有可承接的俱乐部. Coordinator: when merging, keep both (alert from combined, guards from `mp/r3-home`). |
| `scene-play-activity-detail` host 取消活动并退款 confirm → `App/ActivityHostCancelView.swift` `confirmMessage` | Unknown paid count: en read "The paid attendee count is unknown…", zh read 将给 — 位已付款玩家全额退款 (placeholder as data). | **Fixed**: zh now reads 已付款人数未知，暂不能确认退款。 Known counts unchanged. |

## Round 3 continue (113) — host-cancel summary read Chinese in en

On `origin/mp/r3-home` (continue 112) with `origin/ui/combined-r7` merged (receipt conflicts only in other lanes' files: took combined-r7; the BL-201 `transferredTopicID` guard in `App/TopicDetailView.swift` survived). No new mp-home coordinator item (brief last entry 11-29 15:00); sweep still build 8b103a0d8 (covered). Area re-scan of em-dash values: activity 分类 / 集合点 and topic duration "—" match MP `scene-play-activity-detail/index.wxml:34-36` and `pages/topic`.

| MP page → native | Difference | Status |
|---|---|---|
| `scene-play-activity-detail` [C8-05] 取消活动并退款 summary → `App/ActivityHostCancelView.swift:268` via `App/CoreLoopCopy.swift` `tr` | The summary passes 将给 N 位已付款玩家全额退款，不可撤销。… (full-width comma) to `CoreLoopCopy.tr`, whose matcher only knew the half-width-comma sentence, so the **English UI showed the raw Chinese sentence** (P0: untranslated text). | **Fixed**: `tr` accepts both commas; `CoreLoopCopyPluralTests.testPaidAttendeeRefundSentence` adds the full-width case. The confirm dialog zh copy (`:253`) now uses the full-width comma too, matching `:268`. |

## Round 3 continue (114) — 首页 stream card: no "地点 —" placeholder

On `origin/mp/r3-home` (continue 113) with `origin/ui/combined-r7` a55a84742 merged (receipt conflicts only in other lanes' files: took combined-r7). No new mp-home coordinator item (brief last entry 11-29 15:00); sweep still build 8b103a0d8 (covered); k60-states `→ home` rows all closed. Gates: generate_project OK · scaffold PASS · a11y lint 0 new · contract ratchet new 0 (46/46) · design consistency PASS. Level B (Crafted).

| MP page → native | Difference | Status |
|---|---|---|
| `pages/index/index.wxml:234-236` / `:271-273` `v2-status` 地点 (`addressName \|\| address \|\| ''`) → `App/HomeFeedView.swift` `HomeFeedCard.placeRow`, `feedCardLabel` | A stream card without an address printed 地点 — / Place — (placeholder shown as data, OWNER GOAL P0); VoiceOver read "Place unknown". The MP leaves the value blank. | **Fixed**: the 地点 row is hidden when the card has no place (an empty trailing value would read as broken), and the card's VoiceOver label drops the place part too. Cards with a place keep the tappable Maps row (R7-PC-A1-4); 价格 / 时间 unchanged (时间 still falls back to 长期开放). |

## Round 3 continue (115) — k60-states #787: meeting-point map copy in the catalog

On `origin/mp/r3-home` (continue 114) with `origin/ui/combined-r7` merged (receipt conflicts only in other lanes' files: took combined-r7; the BL-201 transfer guard in `App/TopicDetailView.swift` survived). No new mp-home coordinator item (brief last entry 11-29 15:00); sweep still build 8b103a0d8 (covered). k60-states batch 24 handed one copy-only row to home (#787).

| MP page → native | Difference | Status |
|---|---|---|
| `scene-play-activity-detail` 集合点 + 首页 Today card (P28 map snippet) → `App/HomeTodayMeetingPointMap.swift` | k60-states #787: marker title fallback, VoiceOver label and hint were inline `copy(en, zh)` strings outside the catalog (not translatable, label joined with ", " in zh). | **Fixed**: `homeToday.meetingPoint.title` 集合点 / "Meeting point", `homeToday.meetingPoint.label %@` 集合点，%@ / "Meeting point, %@", `homeToday.meetingPoint.openHint` 在地图中打开 / "Opens in Maps" (en + zh-Hans, `Resources/Localizable.xcstrings`) via `appLocalized`; map, marker, hit testing and ids unchanged (`test_accessibility_hardening_wave`, `test_activity_design_structure` pass). Level B. |

## Round 3 continue (116) — activity detail facts: no bare dash

On `origin/mp/r3-home` (continue 115) with `origin/ui/combined-r7` merged (conflicts: `mp-roam-r3.md`, `mp-states-r3.md` took combined-r7; `Resources/Localizable.xcstrings` kept both sides' keys, +3 home keys from continue 115). No new mp-home coordinator item (brief last entry 11-29 15:00); sweep still build 8b103a0d8 (covered); k60-states has no open `→ home` row (#787 closed in 115). Area re-scan for bare-dash placeholders in Home-reachable files.

| MP page → native | Difference | Status |
|---|---|---|
| `subpackageMember/components/cy/scene-play-activity-detail/index.wxml:34-36` activity-meta 分类 (`categoryText ‖ '—'`) and 集合点 without coordinates (`addressName ‖ address ‖ '—'`) → `App/ActivityDetailView.swift` `ActivityDetailMetaSection` | OWNER GOAL P0 / coordinator 18:15 rule ("placeholder as data: use the MP empty copy, or hide the row"): an activity with no category printed 分类 「—」, and one with no place and no coordinates printed 集合点 「—」. | **Fixed** — no category hides the 分类 row (it shows whenever the MP has a value); an unconfirmed meeting point reads 位置待确认 / "Location to be confirmed" (existing key `activityParity.header.meetingPointUnconfirmed`; the MP's earlier 位置待定 wording). 集合点 with a place or map-only, 已报名 (0 人 per MP UI-04), 主题路线 and ids unchanged. Pin `test_activity_registration_parity_w2_06.py` moved with a one-line reason and now forbids `"—"` in the section. Level B (Crafted). |

## Round 3 continue (117) — activity stat bar: no bare dash; merge-marker cleanup

On `origin/mp/r3-home` (continue 117) with `origin/ui/combined-r7` merged. The merge left conflict markers in `Resources/Localizable.xcstrings` (HEAD side empty; took combined-r7's keys, JSON parses again, 22705 keys) and earlier runs had committed markers in eight other lanes' receipts (`a11y-dt`, `ds-consistency`, `mp-activity`, `mp-club`, `mp-journey`, `mp-mine`, `mp-nav`, `mp-publish`): reset to combined-r7. No new mp-home coordinator item (brief last entry 11-29 15:00); sweep still build 8b103a0d8 (covered); k60-states `→ home` rows all closed (#566, #787). Gates: generate_project OK · scaffold PASS · a11y lint 0 new · contract ratchet new 0 (46/46) · design consistency PASS.

| MP page → native view | Difference | Status |
|---|---|---|
| `pages/topic/index/index.wxml:148` statbar (`wx:if="{{statBar.length}}"`, items only when known) → `App/E1ActivityDetailParts.swift` `E1ActivityStatsRow` (premerge fixture surface) | OWNER GOAL P0 placeholder as data: unknown 类型 / 时长 / 价格 / 已报名 printed "—", an unconfirmed place printed "—". | **Fixed** — unknown stats are left out of the bar; an unconfirmed place reads 位置待确认 / "Location to be confirmed" (existing key `activityParity.header.meetingPointUnconfirmed`, same as continue 116). ids `activity.detail.stat.*` unchanged. Level B (Crafted). |

## Round 3 continue (118) — 首页 Today card copy in the catalog

On `origin/mp/r3-home` (continue 117) with `origin/ui/combined-r7` merged (conflicts: `Resources/Localizable.xcstrings` and other lanes' receipts took combined-r7; every key of ours is still present, 22721 keys). No new mp-home coordinator item (brief last entry 11-29 15:00); sweep still build 8b103a0d8 (covered); k60-states `→ home` rows all closed. Gates: generate_project OK · scaffold PASS · a11y lint 0 new · contract ratchet new 0 (46/46) · design consistency PASS. Area re-scan for inline bilingual copy in Home-reachable files (`HomeReturnAndCityDeltaSectionView` / `TopicLikeAndSquareEvictionSectionView` hold zh-only text but are unreferenced, not reachable).

| MP page → native view | Difference | Status |
|---|---|---|
| 首页 Today card (P21/P28 surface over `pages/index/index` stream) → `App/HomeFeedView.swift` `HomeTodayCard` | Same as k60-states #787: eyebrow / title / meta / button copy (今天 · 你的门票, 出示门票, 今天 · 俱乐部活动, 查看活动, 开始一次漫游, 走去一个新地方，点亮地图, 开始漫游) were inline `CYKitCopy` en/zh pairs outside the catalog (not translatable, invisible to the i18n tools). | **Fixed** — 8 keys `homeToday.eyebrow.*`, `homeToday.action.*`, `homeToday.roam.*` (en + zh-Hans, same text as before) via `appLocalized`; layout, ids and actions unchanged. Level B (Crafted). |

## Round 3 continue (119) — activity hero / share card: no "—" title

On `origin/mp/r3-home` (continue 118) with `origin/ui/combined-r7` 04ed58d12 merged (conflicts: other lanes' receipts took combined-r7; `Resources/Localizable.xcstrings` = combined-r7 + our 8 `homeToday.*` keys, JSON parses). No new mp-home coordinator item (brief last entry 11-29 12:40); sweep still build 8b103a0d8 (covered); k60-states `→ home` rows all closed. Area re-scan: every catalog key used in Home / search / search map / activity / topic files resolves in its table (en + zh-Hans); no inline en/zh pairs left. Gates: generate_project OK · scaffold PASS · a11y lint 0 new · contract ratchet new 0 (46/46) · design consistency PASS (`check_contextual_flows.py` and `test_merchant_project_workspace_entry.py` fail the same without this change: pre-existing, not home).

| MP page → native view | Difference | Status |
|---|---|---|
| `subpackageMember/components/cy/scene-play-activity-detail` hero name → `App/E1ActivityDetailParts.swift` `E1ActivityHero`; share card → `App/ActivityDetailView.swift` `shareContent` | OWNER GOAL P0 placeholder as data: an activity with a blank name showed a bare "—" as the large hero title and as the share card title (VoiceOver read "dash"). | **Fixed** — both fall back to the existing key `activity.untitled` 未命名活动 / "Unnamed activity" (en + zh-Hans); named activities, fonts, ids and the header trait unchanged. Activity contract checks pass. Level B (Crafted). |

## Round 3 continue (120) — topic stat bar: stack, never shrink

On `origin/mp/r3-home` (continue 119) with `origin/ui/combined-r7` merged. The merge again left conflict markers: `Resources/Localizable.xcstrings` (HEAD side empty; took combined-r7, JSON parses, 22792 keys, none of ours or combined's lost) and seven other lanes' receipts (`a11y-dt`, `ds-consistency`, `mp-activity`, `mp-club`, `mp-journey`, `mp-mine`, `mp-nav`: reset to combined-r7); `mp-states-r3.md` took combined-r7. No new mp-home coordinator item (brief last entry 11-29 15:00); sweep still build 8b103a0d8 (covered); k60-states `→ home` rows all closed. Not done rows are all simulator / device / coordinator items.

| MP page → native view | Difference | Status |
|---|---|---|
| `pages/topic/index/index.wxml:148` statbar → `App/TopicXcxSections.swift` `TopicXcxStatBar` | OWNER GOAL P0 (layout clipped) / "fix truncation by stacking, never by shrinking type": every tile sat in an equal 1/N column with `.lineLimit(1)` + `.minimumScaleFactor(0.8)`, so 营业时间 「09:00–18:00」 (title3 monospaced, ~130 pt) in a quarter of 375 pt was shrunk and still cut to 「09:0…」; long en units did the same. | **Fixed** — `ViewThatFits(in: .horizontal)`: one row of tiles at their full size when they all fit (non-AX), else a two-column grid where values may wrap; no scale factor, no line limit. Tile content, order, labels, VoiceOver (`.combine`) and id `topic.statBar` unchanged. Level B (Crafted). Needs a simulator pass: topic with 营业时间 + 3 more facts at 375 pt (zh-Hans + en, AX5). |

## Round 3 continue (121) — topic page: no dead-end 参与剧情 entry

On `origin/mp/r3-home` (continue 120) with `origin/ui/combined-r7` merged (conflicts only in other lanes' receipts: `mp-states`, `a11y-dt`, `ds-consistency`, `mp-activity`, `mp-club`, `mp-journey`, `mp-mine`, `mp-nav` took combined-r7; `Localizable.xcstrings` merged clean). No new mp-home coordinator item (brief last entry 11-29 15:00); sweep still build 8b103a0d8 (covered); k60-states `→ home` rows all closed. Not done rows are all simulator / device / coordinator items.

| MP page → native view | Difference | Status |
|---|---|---|
| `pages/topic/index/index.wxml` (no story-join entry; `topic-story` is the club page) → `App/TopicDetailView.swift:645` `TopicStoryParticipationLink` (`App/TopicStoryParticipationHost.swift`) | Extra section vs the MP and OWNER GOAL P0 dead end: every topic with chapters showed 参与剧情 / "Join the story", but `StoryParticipationWriterFactory.makeWriter` is never replaced, so join and answer could only say "Not available yet". Story-flow is on hold. | **Fixed** — new `StoryParticipationWriterFactory.isAvailable` (false while the gated writer is installed); the link shows only when a live writer is composed, so the screen and its id `topic.storyParticipation` come back unchanged the day the route is approved. Nothing else on the topic page moves. Level B (Crafted). |

## Not done / follow-ups
- Needs a simulator pass (continue 118): `wave-today-club` Today card reads the same in en + zh-Hans after the catalog move (eyebrow, button).
- Needs a simulator pass (continue 117): `premerge-*` activity stat bar with no category / duration / price / count shows only 地点 (位置待确认 when unknown) (en + zh-Hans, AX5).
- Needs a simulator pass (continue 116): `rep3-activity-detail` with no category shows no 分类 row; no place reads 位置待确认 (en + zh-Hans, AX5).
- Needs a simulator pass (continue 113): host 取消活动并退款 sheet in en reads "N paid attendees will receive a full refund…" (no Chinese); zh unchanged.
- Needs a simulator pass (continue 112): topic owner 移交给俱乐部 twice → second tap shows 已移交，请到新主题继续配置; 已移交 alert 去配置票种 opens 定价 (en + zh-Hans).
- Needs a simulator pass (continue 110): topic owner transfers once, a second tap on 移交给俱乐部 shows 已移交，请到新主题继续配置; no clubs shows 你还没有可承接的俱乐部 (en + zh-Hans).
- Needs a simulator pass (continue 108): searchmap 筛选 — tap 今天, the row shows a check and 明天 none; turning off 开始日期 clears it (en + zh-Hans, AX5).
- Needs a simulator pass (continue 105): fixture `tickets` ticket 501 header reads 价格待定 / "Price to be confirmed". `ActivityFlowTests.testNullableTicketValuesStayUnknownAndDetailCannotBook` asserts the label "Price unavailable" on the combined card; it did not match the old "—" either, so re-pin it on the Mac (contains "Price to be confirmed").
- Needs a simulator pass (continue 104): `d2-home` city row shows Shanghai ⌄ / 上海 ⌄; the menu checks the current city (en + zh-Hans, AX5 wrap).
- Needs a simulator pass (continue 102): searchmap node → 路线预览 with walking available shows no preview-only note; the offline fixture shows 仅预览路线，不含实时导航 (en + zh-Hans, AX5).
- Needs a simulator pass (continue 100): information detail unknown state shows 返回 and pops (en + zh-Hans).
- Needs a simulator pass (continue 99): topic 评价 average stars and route stop photos grow at AX sizes (en + zh-Hans), default size unchanged.
- Needs a simulator pass (continue 98): `rep3-activity-detail` 已报名 row reads "7 人" / "7 people"; an activity with no count reads 0 人 / "0 people", one registration reads "1 person" (en + zh-Hans, AX5).
- Needs a simulator pass (continue 97): `d2-home` rails — scrolling 编辑精选 / 附近活动 / 即将上线 fades and scales the edge card, the peeking second card stays readable, Reduce Motion shows no change; the card → detail zoom still starts from the tapped card (en + zh-Hans).
- Needs a simulator pass (continue 95): self-play topic in the sweep build shows no price / 立即解锁, the bar reads 暂未开售 and 查看场次 still opens sessions (en + zh-Hans, AX5 stack). Owner: when self-play goes on sale it must be IAP (3.1.1), see release-readiness 14.
- Needs a simulator pass (continue 93): `d2-home` stream card with no price shows 价格 ¥0 起 / "From ¥0" (en + zh-Hans, AX5).
- Needs a simulator pass (continue 91): `rep3-activity-detail` with a linked topic shows 主题路线 · 查看路线 › as the last fact row and opens the topic; a shop-hosted activity shows 商家 under the shop name (en + zh-Hans, AX5).
- Needs a simulator pass (continue 90): topic 随时开玩 → 确认订单 bar shows 合计 · 1 人 + 支付 / Pay; with consent on, 支付 shows the spinner and goes to the payment result with no second sheet (en + zh-Hans, AX5 stacks).
- Needs a simulator pass (continue 89): activity 写评价 opens 评价场次 with the hint first and 发布评价 at the bottom; topic 评价路线 the same without the hint; a failed post shows 评价没有发布 + 重试 (en + zh-Hans, AX5).
- Needs a simulator pass (continue 88): `rep3-activity-detail` 评价 shows 写评价 under the count and above the reviews / 还没有评价, note as footer (en + zh-Hans, AX5); `ActivityFlowTests` still finds `activity.openReview` and `activity.detail.readOnly`.
- Needs a simulator pass (continue 87): `rep3-activity-detail` 票种 with one ticket opens the lineup; with two tickets both closed, 查看阵容与截止时间 expands / 收起阵容 collapses; undated ticket shows 场次时间待定 (en + zh-Hans, AX5). (No UI test reads the deadline or lineup ids.)
- **Owner asset (design review 11-29):** Home action-banner posters (`images_home_banner_friends/club/merchant`) are the MP Memoji art; App Store screenshots need licensed event photos. Drop three jpgs into those imagesets (same names) and nothing else changes. Memoji are Apple artwork, so replace them before screenshots either way.
- Needs a simulator pass (continue 85): topic 评价 rows show name/date with trailing stars, the unrated review has no stars, AX5 stacks (en + zh-Hans); `TopicFlowTests.testReviewSummaryKeepsServerTotalAcrossDifferentRoutesAndReopen`.
- Needs a simulator pass (continue 84): topic 组队 card rows show up to three faces and "12/5 19:30 · 地点" (en "12/5, 7:30 PM · Place"); the lobby title carries the session time (en + zh-Hans, AX5).
- Needs a simulator pass (continue 83): topic contact sheet with a failing save shows the red footer and stays open (en + zh-Hans, AX5).
- Needs a simulator pass (continue 80): route preview first load shows the map-card skeleton, then the route map + steps (en + zh-Hans, AX5, dark).
- Needs a simulator pass (continue 76): activity detail review without a rating shows name, date and text with no stars row; AX5 stacks name over date (en + zh-Hans).
- Needs a simulator pass (continue 75): activity list, search 灯笼 with no results shows 清除搜索 / Clear search; tap shows the 进行中 list again (en + zh-Hans, AX5).
- Needs a simulator pass (continue 74): `discovery` fixture first read shows card skeletons, then the shelves; empty home shows 重试; 路线 sheet first read shows feed-card skeletons (en + zh-Hans).
- Needs a simulator pass (continue 73): 首页 AI card at AX5 (today row stacked, NPC chat under the line) en + zh-Hans.
- Needs a simulator pass (continue 72): `d2-home` pull to refresh keeps the rails and stream, shows 正在更新… under 附近活动 / 即将上线 and 编辑精选, then the new cards (en + zh-Hans); AppUnit `HomeFeedReturnModelTests` + `NormalHomeRuntimeRecoveryTests`.
- Needs a simulator pass (continue 71): `d2-home` rail cards with no price show date · place only; `wave-today-club` with no start time shows the place row only (en + zh-Hans).
- Needs a simulator pass (continue 68): topic → 我的游玩记录 first load shows three redacted rows, the run card shows two card blocks (en + zh-Hans, AX5, dark).
- Needs a simulator pass (continue 67): topic detail first read shows the detail skeleton (cover, title, lines) then the page (en + zh-Hans, AX5, dark).
- Needs a simulator pass (continue 66): `d2-home` first read shows the page skeleton (banner, rail cards, stream cards) then content; rails load with two shelf skeletons; searchmap filter 品类 loading row (en + zh-Hans, AX5, dark).
- Needs a simulator pass (continue 60): en `d2-home` hero reads "Join events with friends · Browse events" on one row (iPhone 17, default size; AX5 stacks).
- Needs a simulator pass (continue 59): `rep3-activity-detail` 集合点 row — primary label, tinted place, whole row taps to Maps (en + zh-Hans, light/dark, AX5).
- Needs a simulator pass (continue 53): `d2-home` feed theme card with 城市定向 eyebrow + title + tags inside the scrim (en + zh-Hans, AX5), no eyebrow for other play types.
- Needs a simulator pass (continue 52): searchmap selected 商家节点 / 附近 / public-layer pin shows the P45 card (photo or name, fact line, 查看详情) in en + zh-Hans, AX5.
- P45 remainder (continue 52): place card as a detent sheet over a full-screen map with a dotted walking line + minutes chip — with the searchmap map-first restructure.
- Needs a simulator pass (continue 51): self-play topic with no sessions shows no 查看场次 in the bar; with sessions it opens the session sheet (en + zh-Hans).
- Needs a coordinator check (continue 51): native `topic.activities` section (MP has none).
- ~~主题详情 评价: double write entry in the empty state~~ — closed in continue 15 (UI test assertion flipped; needs a simulator run).
- ~~成为俱乐部 opens as a sheet~~ — closed: mp-nav r3 pushes it.
- ~~活动列表 邀约 link hidden while loading / failed~~ — closed in continue 3.
- Needs a simulator pass: P21 bar height over each tab's last row, zoom source/destination match on iOS 18 and 26, Reduce Motion crossfade, the roam HUD's persistent sheet inside the cover.
- Re-scan after the queue (r3 continue): home hero / rails / stream / consent card / activity list / activity detail / topic detail have no `.font(.system(size:))`, `.tracking`/`.kerning`, custom fonts or transparent-bar chrome; 编辑精选 footnote, per-rail 正在更新…, stream failed/empty/loading-more/no-more and 长期开放 all present.
- Needs a simulator pass: `d2-home` first frame without the launch-screen fade (continue 3) and the 类别 capsules in en + zh-Hans.
- Needs a simulator pass: 4:3 banner card height under the large title on small phones (first rails should stay near the fold).
- ~~首页 city tap-to-relocate (MP `onTapHomeCity`)~~ — closed in continue 32 (menu 使用当前位置, on-device match).
- Needs a device pass (continue 32): city menu 使用当前位置 with consent agreed / not agreed / revoked, en + zh-Hans.
- Needs a simulator pass: 20-item city menu in en + zh-Hans.
- Needs a simulator pass: `rep3-activity-detail` hero (no live line when ended, light 已结束) and the footer as the one main button (continue 6).
- Needs a simulator pass: `d2-home-offline` now renders the per-rail failure + feed error states; `d2-search-results` now shows the result list.
- Needs a simulator pass (continue 7): `rep3-activity-detail` with no footer bar and the plain hero; `d2-search-results` kind-icon covers; zh fixtures on `d2-home` / `wave-today-club`.
- Needs a simulator pass (continue 8): `d2-home-offline` with the hero above the offline state; `d2-search-results` zh rows; `d2-search` without the test capsules.
- Needs a simulator pass (continue 9): `rep3-activity-detail` and `d2-search(-results)` without fixture/synthetic names.
- Needs a simulator pass (continue 10): `d2-search-results` text rows without image frames; `rep3-activity-detail` hero with the fe-night cover.
- Needs a simulator pass (continue 11): 编辑精选 card with club / Beta 试玩 row above the title.
- Needs a simulator pass (continue 12): zh `d2-search-results` row names.
- Needs a simulator pass (continue 14): `d2-home` 编辑精选 card name.
- Needs a simulator pass (continue 15): activity detail 「N 人已报名」 section header (and the `ActivityFlowTests` label "12 going").
- Needs a simulator pass (continue 15): `TopicFlowTests.testKnownEmptyTopicReviewsUseChineseEmptyStateWithoutZeroStars` with one write entry.
- Needs a simulator pass (continue 16): `d2-search` / `d2-search-results` without the 示例内容 row.
- Needs a simulator pass (continue 17): `d2-search-results` result-scope chips row (全部 / 主题 n / 活动 n …) in en + zh-Hans, and that it hides while the field is active.
- Needs a simulator pass (continue 18): `d2-search-results` without the 搜索 button above the results.
- Needs a simulator pass (continue 19): `rep3-activity-detail` 已结束 / Ended readable on the hero in en + zh-Hans, light and dark.
- Needs a simulator pass (continue 20): `rep3-activity-detail` fact rows with leading icons in en + zh-Hans, AX5 (LabeledContent stacks).
- Needs a simulator pass (continue 21): `d2-search-results` rows with plain kind / area lines (one leading edge) in en + zh-Hans, AX5.
- Needs a simulator pass (continue 21): `wave-today-club` meta line time-only in en + zh-Hans.
- Needs a device pass (continue 22): selection haptics on the search result-scope chips.
- Needs a simulator pass (continue 23): `d2-search-empty` (没有找到 / no results) and `d2-search-failed` (没能完成搜索 + 重试) in en + zh-Hans.
- Needs a simulator pass (continue 24): `d2-home-empty` (暂时没有主题 / No themes right now) and `d2-home-failed` (编辑精选加载失败 + 重试 above 附近活动) in en + zh-Hans.
- Needs a simulator pass (continue 25): `wave-today-club` full card (cover, time/place icon rows, meeting-point map) in en + zh-Hans, light/dark, AX5.
- Needs a simulator pass (continue 26): searchmap selected-marker sheet with 查看活动详情 + 查看关联主题 in en + zh-Hans, AX5.
- searchmap full-screen map-first layout (MP `pages/searchmap`): needs a simulator run before restructuring `SearchMapExplorerView`.
- Needs a simulator pass (continue 26): searchmap 筛选 sheet order (Find shops → Date → Price → Sort) in en + zh-Hans.
- Needs a simulator pass (continue 27): `wave-today-club` with the city-camera photo cover; `rep3-activity-list` / `rep3-activity-list-failed` in en + zh-Hans (cards with the cover fallback, status badges, 邀约 link; error + 重试).
- Needs a simulator pass (continue 28): activity share sheet Share link button under Share image in en + zh-Hans, AX5.
- Function audit P2-3d (关联玩法模板 tap, needs a decision). P2-3b fixed in continue 31.
- Needs a device pass (continue 31): city consent 同意 asks for location once and sets the 首页 city label (Shanghai / Hangzhou).
- Needs a simulator pass (continue 28): 首页 map button opens the explorer titled with the 首页 city and 搜索此区域 enabled.
- Needs a device pass (continue 29): 首页 city rail with location not determined shows no prompt and loads around the chosen area.
- Needs a simulator pass (continue 30): `d2-home-empty` with the 看看活动 / See activities button in en + zh-Hans, AX5.
- Needs a simulator pass (continue 33): `d2-home` greeting 今天去哪？ / role label in secondary, short 编辑精选 subtitle; activity / topic detail "···" menu, en + zh-Hans.
- Needs a simulator pass (continue 34): `rep3-activity-detail` with an upcoming fixture date shows Add to Calendar under the hero date (en + zh-Hans, AX5); device pass: the system editor opens prefilled and Cancel/Add both close the sheet.
- Needs a simulator pass (continue 35): `rep3-activity-detail` 「N 人已报名」 avatar wrap (en + zh-Hans, AX5: avatars grow, still wrap) and the en "When · …" hero line; UI test `testPeopleOpenExactProfilesAndPreserveReadOnlyRowsAfterBack`.
- Needs a simulator pass (continue 37): `rep3-activity-detail` map snippet under 集合点 (en + zh-Hans, light/dark, AX5: height scales, capped 220 pt); tap opens Maps.
- Needs a simulator pass (continue 38): `d2-search-results` per-kind second lines and the scope chips running to the screen edge (zh: 商家 chip partly visible past the inset), en + zh-Hans.
- Needs a simulator pass (continue 39): guest `d2-search-results` shows the 俱乐部 lane and no sign-in gate (en + zh-Hans); `SearchMapFlowTests` guest tests.
- Plan audit H-04b (continue 39): guest city nodes on the map search — needs a Release-composition test + simulator.
- Needs a simulator pass (continue 40): start a city run, switch tab, tap the mini bar → 回到游戏 pushes the game (bar hidden), back returns to the HUD, 收起 closes; the run is not restarted (same coordinator); en + zh-Hans, AX5.
- Needs a simulator pass (continue 40): 首页 更多玩法 menu without 动态 while the community gate is closed, with it when open.
- Needs a simulator pass (continue 32): `d2-search` 类别 card with six capsules wrapping in en + zh-Hans, AX5.

- Needs a simulator pass (continue 41): signed-in 首页 load and pop-to-root send no `registration/my-joined` read; the home widget still shows the next ticket.
- Needs a simulator pass (continue 42): `d2-home` hero card with title + action inside (en + zh-Hans, AX5 stacks); `d2-home-offline` prominent Retry.

- Needs a simulator pass (continue 44): `d2-search-empty` description quotes the query + tip in en + zh-Hans, AX5.
- Needs a simulator pass (continue 45): 首页 consent card (en + zh-Hans, AX5: buttons stack, privacy line wraps).
- Needs a device pass (continue 43): topic 收藏 success haptic on save, warning on rollback, none on page open.
- Needs a simulator pass (continue 47): en `d2-home` hero title + Sign up on one row (iPhone 17, default size).
- Needs a simulator pass (continue 48): stop rows with a shop (shop name, address → hours → gift) in en + zh-Hans, AX5.
- Needs a coordinator check (continue 48): free-explore 地点 stop list (MP hides it; native shows it).
- Needs a simulator pass (continue 49): free-explore topic with `perkSellableCapacity` shows 本期可售 N 张 above the sessions (en + zh-Hans, AX5).
- Needs a simulator pass (continue 48): topic with no stops, 路线 tab shows the 路线配置中 empty view + 浏览其他主题 (en + zh-Hans, AX5).
- Needs a simulator pass (continue 50): topic stat row with the 主题徽章 cell + three facts at 375 pt (en + zh-Hans), AX5 stacked; badge sheet opens with name + earn line; cover topic shows the intro line under the title.
- Needs a simulator pass (continue 50): topic with no chapters, 故事 tab shows the 路线配置中 empty view + 浏览其他主题 (en + zh-Hans, AX5).
- Follow-up (continue 50): draw `finishMedalImg` inside the medal once topic images are readable in Release (`RetainedPublicImageReader`).

- Needs a simulator pass (continue 54): signed-in role whose club/list returns 403. Search 灯笼 shows topic/activity/shop rows and the 当前身份不能搜索俱乐部 line; the 俱乐部 chip shows no 没有找到 (en + zh-Hans, AX5).
- Needs a simulator pass (continue 56): `d2-search-results` first search shows three redacted rows (en + zh-Hans, AX5), refresh with rows shows only the footnote.

- Needs a simulator pass (continue 58): `d2-search-results` chip strip spacing tight above the result card (en + zh-Hans, AX5).

- Needs a simulator pass (continue 61): 首页 stream first load shows two skeleton cards under 主题 / 活动 (en + zh-Hans, AX5), then the cards.

- Needs a simulator pass (continue 62): searchmap 全部结果 sheet first load shows two skeleton cards (en + zh-Hans, AX5).
- Needs a simulator pass (continue 63): search 类别 first load shows four redacted capsules (en + zh-Hans, AX5 column).
- Needs a simulator pass (continue 65): `d2-home-offline` 重试 / Retry at large control size (en + zh-Hans, AX5).
- Needs a simulator pass (continue 64): `d2-search` first frame shows the 类别 skeleton (never a missing section), then six capsules (zh + en).
- Needs a simulator pass (continue 63): en signed-in keyword search shows unified rows as "Topic · City topic" (no Chinese labels).

- Needs a simulator pass (continue 70): searchmap with a date/price filter and no results shows the filtered-empty line + 清除筛选; tapping it reloads the area unfiltered (en + zh-Hans, AX5).
- Needs a simulator pass (continue 69): search map node / merchant detail and the area read show redacted shapes on first load (en + zh-Hans, AX5).

- Needs a simulator pass (continue 106): signed-in search map 地图上的更多地点 panel shows localized chips / statuses (no raw keys) and no panel when signed out (en + zh-Hans, AX5).
- Needs a simulator pass (continue 94): `cur2-unified-search` shows redacted rows then results; a zero-result keyword shows the system search empty state; a failing page shows 重试 (en + zh-Hans, AX5).

- Needs a simulator pass (continue 114): 首页 stream card with no address shows 价格 + 时间 only (en + zh-Hans, AX5).

## For other lanes
- mp-activity: `App/OfficialEventDetailView.swift:27-40` collective progress prints "—%" and "— / —" when `percent` / `current` / `threshold` are missing (placeholder as data); hide the number or use the MP copy (continue 102).
- release-readiness: item 14 app side is done on `mp/r3-home` (continue 95): with no self-play flow the topic page shows no price, no 立即解锁 / 自玩通行证 entry and the bar reads 暂未开售. Selling the pass later stays the owner's IAP decision.
- mp-publish: `App/DiscoveryTemplateBrowserView.swift:196` stale topic push shows a bare `Text("social.changed")` (unstyled sentence, k60 H1 pattern); use `MemberMissingLinkState(title: "social.changed", identifier: ...)` like `SearchMapExplorerView` (continue 77).
- ds-consistency: in the 01:51 sweep (d70797fe2) the `d2-home-offline` Retry still renders small although its `ContentUnavailableView` has `.controlSize(.large)` (run 61). Other states inside a List row may show the same; mp-home put the size on the button itself (continue 65).
- mp-states: the `MapPublicLayerSectionView` signed-out line note (`mp-states-r3.md:541`) is done on `mp/r3-home` (continue 106): guests see no panel.
- mp-states: the 00:30 "signed-in user sees the Sign up hero" item on `d2-home` is answered on `mp/r3-home` (continue 60). The MP shows 和朋友报名活动 to every visitor and it opens the activity list, so the slide stays; the en label is now "Browse events". Please do not hide the slide for signed-in players.
- en-layout / publish lanes: other 类别/品类 keys still read "Groups" in en: `mapActivity.categories` (品类), `playkitAuthor.categories`, `projectEdit.categoriesTitle`; likely "Categories".
- mp-states: the 07:05 `d2-home-empty` next-step item is done on `mp/r3-home` (continue 30); `r3-roam-routes-empty` stays yours / mp-roam.
- Needs a simulator pass (continue 78): topic with a window activity + two sessions shows only the two sessions sorted by start under 日期; window-only topic shows 选择票种 with 随时可玩 · 至 … (en + zh-Hans).
