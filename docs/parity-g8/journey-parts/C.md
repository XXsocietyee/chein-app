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
