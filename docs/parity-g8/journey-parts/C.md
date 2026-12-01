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

PART-STATUS: PARTIAL - all 8 screens compared row by row and every in-lane FIX fixed; 7 groups of FIX-BLOCKED items remain (NativeR2 / other-lane files, UI-test pins, owner decisions).
