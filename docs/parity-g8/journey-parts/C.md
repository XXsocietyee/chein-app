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
