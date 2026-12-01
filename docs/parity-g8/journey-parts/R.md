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
continue, info button, arrival order, passport captions), `47a196e45` (place-card category), `c0c15ea4c` (check-in haptic).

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
| Check-in success celebration (js:4582) | none | FIX → fixed in c0c15ea4c (system success haptic on a new confirmed shop) |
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

PART-STATUS: DONE - every screen, sheet and state of pages/roam/index compared; 12 fixes made, 11 rows FIX-BLOCKED (NativeR2 lane, backend, Core contract or owner decision)
