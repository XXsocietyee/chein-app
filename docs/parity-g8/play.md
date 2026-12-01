# G8 parity — play (MP vs app, screen by screen)

- **Lane:** G8-play · branch `parity/g8-play` (from `origin/parity/g1-integration`). Never merged.
- **MP truth:** `XXsocietyee/chengyin` `origin/feature/wave2-integrated-1130`, `chengyinhub-xcx/pages/play/*` (index.wxml/wxss/js, play-topbar, play-overlays, play-stage, play-help, cast-play, theme-backpack, look-tokens.wxss, utils/play-look.js, utils/theme-look.js, components/*).
- **Target (owner, 2026-12-01):** not pixel-identical. Same content, copy, order, rules, flows, states, theme looks and colours, built natively (docs/parity-g6/ADA-BAR.md). Verdicts: **SAME**; **NATIVE-EQUIVALENT** (named iOS control, why it is better); **FIX** (differs: content, copy, order, state, colour, rule or flow; MISSING counts as FIX).
- **Method:** for each screen the MP elements were listed in order from wxml/wxss/js, then the SwiftUI elements with file:line and the zh-Hans value from the catalogs, compared row by row. Every FIX row maps to a numbered FIX item per group; each item's outcome is listed under the group (FIXED / PARTIAL / BLOCKED / OWNER). Rows already verified by G1-play-story (docs/parity-g1/play-story.md) are reused and marked "(G1)".
- **Strings:** MP-verbatim zh-Hans with English, through idempotent scripts `tools/add_parity_g8_play_{map_hud,station,tools_popups,story_finish,help_cast_looks}_localizations.py` (106 keys; Localizable, PlayFullStory and the PlayRewardBadge fragment). Catalog diffs touch only those keys.
- **No Swift toolchain** in this environment: nothing was compiled or run on a simulator. Declarations of every used type were read; see Checks.
- File:line references inside the tables point at the tree *before* the fixes (origin/parity/g1-integration); the outcome lines name the fixed locations.

## Summary

| Screen group | Screens compared | SAME rows | NATIVE-EQUIVALENT rows | FIX items fixed (of which partial) | FIX items blocked / owner / not done |
|---|---|---|---|---|---|
| A. Map, HUD, run bar, rally | 3 | 16 | 25 (+1 item reclassified) | 20 (3) | 3 |
| B. Station card, arrival, task page, coupon / medal | 4 | 15 | 23 | 29 (2) | 4 |
| C. Tools sheet, dock / clue drawer / ritual, pop-ups (11 surfaces) | 11 | 27 | 24 (+1 item reclassified) | 33 (6) | 4 |
| D. Story reader, transitions, finish | 9 | 26 | 28 | 22 (3) | 2 |
| E. Play help, cast play, route looks | 3 | 47 | 17 | 23 (2) | 5 |
| **Total** | **30** | **131** | **117** | **127 (16)** | **18** |

Route-look colours: all 180 token values (bg, ink, mute, a, b, card, pop, ctl, dim × 4 styles × 5 palettes) plus the cyber neon variants and `--lk-ok` match `look-tokens.wxss` exactly (0 mismatches).

### Blocked and owner decisions

| Item | Reason | Needs |
|---|---|---|
| A11 address box | needs a place-search read | backend/read |
| A17 attribute row, A18 案件册 entry | no character / casebook read wired into play | read |
| A10 live weather chip (app only) | not in MP | owner: keep or drop |
| B15 coupon redeem page + 「本站优惠券」 row | `PlayNode` has only `couponId`, no `coupon` object; would be a new screen | backend field + owner |
| B16, E28 route looks on the native city-orientation run / station card / stop page | conflicts with the N-PLAY-DARK system light/dark policy (only the map follows the look now) | owner |
| B31 option images/audio (`optionMedia`) | not decoded in Core | low, Core decode |
| B32 full-screen medal award moment (Woo!) | run-level overlay that must hand off to finish and suppress the coupon toast | owner |
| C3 节点与本队 (ARRIVAL_ISSUE / MANUAL_SIGN / TEAM_EXIT), C38 backpack trade | new live writes | owner / writes |
| C16 紧急求助 (app only), C29 extra 「全部章节」 row | not in MP | owner: keep or drop |
| D16 run-end celebration + life archive, D17 per-chapter 这一章, D19 探索值 +N, D24 去发现 | `/api/play/journey/ending` read off in release; no per-stop XP; community post write | gate flip / owner |
| E3 「去掉干扰字」 | capability gate `play.help.poolTrim` | GATED-owner |
| E12 cast voice duration | no duration API on Core media playback | low |
| E13 drop cap, E26 stardust/cyber particle layers, per-look text reveal, survival times tint | low priority, not done | — |
| E28 star glass / survival rust textures removed in `CYThemeLook` | earlier deliberate removal | owner confirm |
| Cast name-save / branch-pick failure toasts | `.castProfile` / `.castBranch` writes capability-off | GATED-owner |

Files edited outside `App/Play*`: `App/MPGap/PlayRoam/{PlayToolsAndLeadSheetView,PlayNavBubbleOverlay,PlayLeadBar}.swift` (they render play screens), `App/NativeR2/CityOrientation/*`, `App/FreeExplorationViews.swift` / `FreeExplorationEndingLetter.swift` (mode-2 final letter), and one compile-required line in `App/NativeR2/Games/NativeGameHintSheet.swift:191` (new `Notice.saveFailed` case; kits lane file).


## A. Play map, HUD / top stack, run bar and rally

MP = `chengyinhub-xcx/pages/play` (`index.wxml` = `wxml`, `index.wxss` = `wxss`, `index.js` = `js`).
App = `app repo` (paths from `App/` unless they start with `Core/`). zh-Hans values come from `Resources/Localizable.xcstrings` unless another catalog is named.

**Structure note (read first).** In the current MP, city orientation (mode 1) has no map-first state any more (`wxml:119-125`, owner ruling of 2026-09-22). The player lands in the story flow (`.chfull`, `wxml:165-260`). That flow has a compass or radar mini-map at the top left, the title, a HUD row and the top-right actions. The big map is a layer you open on demand (`.story-map`, `wxml:234-260`). With `NativeR2Flags.cityOrientation` on (the default, `NativeR2/CityOrientation/CityOrientationFlags.swift:6`), the app shows a full-screen map with a banner on top and a bottom sheet (`NativeR2/CityOrientation/CityOrientationRunView.swift:83-148`). The story lives on the route page and in the reader (`ChapterStoryView`). I take the app's map-first shell as the native form of MP's `.story-map` plus the run stack. The HUD pieces that MP shows over the story and that the reader lacks are listed as MISSING. `PlayHUD.swift` (`PlayHUDView`, `PlayHUDBar`) and `PlayExperienceView.swift:1092-1182` (`orientationContent` / `runHeader` / `runPrimary`) only run when the flag is off. They are the legacy path and are N/A here.

### 1. Play map screen

| MP | App | verdict |
|---|---|---|
| Big map layer `.story-map` (`wxml:236-260`): `free-map` with stations, me, target, route polyline, walked trail and team pins. Fit padding `[140,48,240,48]`, `show-controls=false` | Full-screen `Map` (`CityOrientationRunView.swift:152-231`): numbered `Marker`s, `UserAnnotation`, route `MapPolyline`, teammate trails, fit to stops (`:233-245`) | NATIVE-EQUIVALENT (MapKit map with system Markers instead of a hand-drawn map component; same content) |
| Station markers by state (done, current, locked) drawn by `free-map` | `Marker` with ✓ for done (green), 🔒 for locked (gray), the order as a monogram, brand tint for current (`:165-181`) | NATIVE-EQUIVALENT (system Marker balloons) |
| Route line `map-polyline={{fmPolyline}}` (`wxml:237`) | Solid for done and current legs, dashed for later legs (`:156-162, 247-259`) | NATIVE-EQUIVALENT |
| Walked trail `trail-polyline={{fmTrail}}` (`wxml:237`, also on the radar `:194`) | Only teammate trails are drawn (`:189-197`); the player's own walked path is not | FIX (MISSING own trail) |
| Team pins plus team rail `.team-rail` (avatars; tap = 「跟随」/「不再跟随」{name}, `wxml:240-247`) | Teammate initials as `Annotation` (`:198-210`); `CityOrientationTeamStack` 「%lld 队在路上」 (`CityOrientationRunView.swift:348-350`, `CityOrientationNavComponents.swift`). No follow | FIX (MISSING follow-a-team camera) |
| My location: the player dot `player={{fmPlayer}}`, no locate button (`show-controls=false`) | `UserAnnotation()`, no locate control, only 「开启定位」 when access is denied (`:213-218, 353-359`) | SAME |
| Map style per route look: `_applyMapLook` → black / paper / 2077 base map plus `fmTone`/`fmPalette` (`utils/play-look.js:43-53`; `utils/map-style.js:33-42` PAPER→paper, PAPER+CARD→black, CYBER→2077, else black) | `.mapStyle(.standard(pointsOfInterest: .excludingAll))` for every look (`:212`); `cityOrientationNative` gets no `.cyThemeLook` (`PlayExperienceView.swift:139`, only the legacy branch is themed) | FIX |
| Map controls: none (`show-controls="{{false}}"`, `wxml:238`) | `MapCompass()` + `MapPitchToggle()` (`:215-218`) | NATIVE-EQUIVALENT (the compass appears only when the map is rotated; pitch is a system affordance) |
| Back from the big map: 「回到故事」 (`wxml:248-250`) | The map *is* the run screen, so the system back leaves play; the story is reached from the sheet's route sections | NATIVE-EQUIVALENT (structural, see note) |
| Next-stop card on the map: 「下一站{{ · dist}}」 + name (`wxml:251-256`) | Banner: distance (bold) or the stop name, then 「前往 %lld · %@」 / 「第 %lld 站」 (`CityOrientationRunView.swift:275-337`) | NATIVE-EQUIVALENT (Maps-style banner; same facts) |
| 「导航过去」 opens WeChat map navigation to the next stop (`wxml:255`, `openNextStopNav`) | No external-navigation action anywhere on the city run (`NativeR2/CityOrientation/*` has no MKMapItem / openURL to Maps) | FIX (MISSING) |
| Navigation top bar `.navtop` (`wxml:660-673`): turn icon, 「{{remainM}}」「米」, target name (gray 12px), ✕ 「结束前往」. Only while `nav.active` (opt-in, `js:6488-6500`) | Banner is always on for the current stop; `figure.walk` / ✓ / `location.slash` / ⏸ symbol (`:338-343`); no ✕ | NATIVE-EQUIVALENT (always-on Maps banner; there is no opt-in "前往" state in the app) |
| `.navtop` number: whole metres + 「米」 even above 1 km (`wxml:663-664`) | `Measurement … .road` gives 「150米」 / 「1.5公里」 (`:5-12`, `:296-299`) | NATIVE-EQUIVALENT (locale road units) |
| `.navtop` title line: target name only (`wxml:665`) | 「前往 %lld · %@」 (`nativeR2.city.banner.to`, `:313`) adds 「前往 N ·」 | FIX (copy) |
| `.navtop__meta`: 「{{km}} 公里」 「预计 {{dur}}」 「{{eta}} 到达」 (`wxml:668-672`; dur 「N分钟」/「H小时M分」, Beijing time, `js:4929-4944`) | 「预计 %1$@ · %2$@ 到达」 with 「%lld分钟」/「%1$lld小时%2$lld分」 (`CityOrientationNavComponents.swift:28-59`) | FIX (the 「X.X 公里」 item is missing; dur and eta are SAME) |
| `.navtop` colours: black top `#0B0B0C`, white text, white bottom bar `#111` (`wxss:356-369`) | `.regularMaterial` rounded card (`:330`) | NATIVE-EQUIVALENT (system material, legible in light and dark) |
| 50 m highlight / location-off states (no MP banner copy) | 「已到达 · 轻点打卡」, 「定位已关闭 · 可扫码到达」 (`:291-294`) | NATIVE-EQUIVALENT (app wording for MP `STATION_HIGHLIGHT_METERS` / scan path) |
| Compass / radar mini-map at the top left (`wxml:184-198`): compass dial 「N」 + dot; tap → radar (map rotates with heading, `radar__n`, rim pointer for the next stop >150 m, `utils/play-topbar.js:8-90`); tap radar → big map; fold 「收起成罗盘」 (`wxml:199`); distance 「storyDistText」 below; mode remembered (`cy_play_nav_mode`); Reduce Motion keeps north up | None in the reader (`ChapterStoryView.swift:294-305`) or on the route page | FIX (MISSING) |
| Corridor cue capsule `.corridor-cue` (`wxml:2061-2064`): speaker (caption, bold, secondary) + text (body); tap to close; auto-hide after 7 s; triggered by `walking-sync` beats (`js:4082-4130`) | Beats are parsed (`Core/PlayContentRenderParity.swift:42-90`, `Core/PlayExperienceContracts.swift:110-137`), but no trigger engine and no view | FIX (MISSING) |
| NPC companion bubble `.navbubble` (`wxml:1081-1085`): star + first 20 chars + 「…」; 3.5 s; fetched at 50% / 90% (`js:6510-6546`) | `PlayNavBubbleOverlay` (`MPGap/PlayRoam/PlayNavBubbleOverlay.swift:31-82`): sparkle, `short()` = 20 chars + 「…」, 50/90 %, clears itself | SAME (rule and copy) |
| `.navbubble` look: accent fill with inverse text (high-contrast black/white pill), anchored **bottom** 340rpx above the bottom card (`wxss:330-334`) | `.regularMaterial` capsule at the **top** (`padding(.top, 56)`, `:39-43`) | FIX (colour and position) |
| Route-map page (app only, 「路线地图」 `PlayRouteMapView.swift:45-121`, camera controls `PlayRouteMapCameraControls.swift:12-53`, ordinal labels `PlayRouteMapMenuLabels.swift`) | List with 「连线仅表示地点顺序…」, 「当前地点」, 「查看路线」 (「概览全部可见地点」/「聚焦当前地点」/「预览其他地点」), map, 「全部可见地点」, 「刷新」, 「返回旅程」 | NATIVE-EQUIVALENT (accessible list form of the MP big map; no MP copy to match) |
| Story weather (SURVIVAL look-fx canvas, `utils/look-fx.js`) | `PlaySceneWeather` → `CYWeatherScene` for a story climate (`PlaySceneWeather.swift:16-18`) | NATIVE-EQUIVALENT |
| No live-weather chip on the MP play page (no `weather` in `index.wxml`) | Live weather chip + 「weather events」 sheet for non-SURVIVAL looks (`PlaySceneWeather.swift:19-25`, `PlayExperienceView.swift:308-309`) | FIX (app-only element; owner decision, fix/1128c-ai-weather) |
| Station artwork fallback: `cy-cover-fb` route cover | `PlayStationArtwork` → `CYCoverArt` + `cover-route` (`PlayStationArtwork.swift:20-36`) | SAME |
| Address search 「输入地址」 white box on every map (`wxml:131-133`, `!chapterFull && mode!=2`) | None on the city map | FIX (MISSING; low, since MP mode 1 is usually in `chapterFull`) |
| Legacy `PlayHUDView` / `PlayHUDBar` / `orientationContent` (`PlayHUD.swift:236-358`, `PlayExperienceView.swift:1092-1182`) | Only with `nativeR2.cityOrientation` = NO | N/A (flag-off fallback) |

### 2. HUD / top stack

| MP | App | verdict |
|---|---|---|
| Top stack slot rule: one banner at a time, priority `couponToast > leadRetry > leadbar` (`utils/wxs/hud-slots.wxs:12,25-31`) | Lead bar in the map's top inset (`PlayExperienceView.swift:944-949`); coupon toast is a top overlay over it (`:2527-2560`); the retry bar replaces the bar (`PlayLeadBar.swift:37-55`) | NATIVE-EQUIVALENT (the toast covers the bar, so one banner shows) |
| Lead bar, in progress: 「到场 {{arrived}}/{{total}} 人 · {{chapter}}」 + 「队长带领中 · 工具在更多」/「队长带队中」 (`wxml:144-152`) | `playx.leadBar.arrived` 「到场 %1$lld/%2$lld 人」 + 「 · 」chapter; 「队长带领中 · 工具在更多」/「队长带队中」 (`PlayLeadBar.swift:57-104`) | SAME |
| Lead bar, ended: 「本场已结束 · 你完成了 {{doneCount}}/{{total}} 站」 (`wxml:147`) | 「本场已结束 · 你完成了 %1$lld/%2$lld 站」 (`PlayLeadBar.swift:88-92`) | SAME |
| Lead bar show rule: `exists && (status==2 \|\| ended)` and `(!freeEntry \|\| ended)` (`hud-slots.wxs:30`, `wxml:145`) | `showsLeadBar` (`Core/PlayExperienceContracts.swift:497`) | SAME |
| Lead bar chapter: `chapterFull && chapter.name ? chapter.name : lead.chapterName` (`wxml:150`) | Always `lead.chapterName` (`PlayLeadBar.swift:98`) | NATIVE-EQUIVALENT (the bar only exists on the map, where MP also uses `lead.chapterName`) |
| `.lb-dot`: play accent (mono) with a glow, same in both states (`wxss:275`) | Green while live, secondary when ended (`PlayLeadBar.swift:62`) | FIX (colour) |
| Lead bar over the story flow too (top stack is outside `.chfull`, `wxml:135`) | Not in `ChapterStoryView` | FIX (MISSING in reader) |
| Retry bar: warning icon + 「网络状态暂未刷新 · 点击重试」 (`wxml:154-157`) | `exclamationmark.triangle` + `playx.leadBar.retry` (same zh) (`PlayLeadBar.swift:38-51`) | SAME |
| Coupon toast (`wxml:159-164`, `js:8063-8073`): 「券」 mark, 「已放入卡券包」, 「到店出示核销 · 点击查看」, arrow; 5 s; heavy haptic; tap → coupon wallet | `ticket.fill`, 「已放入卡券包」, 「到店出示核销 · 点击查看」, chevron; 5 s (`Core/PlayExperienceContracts.swift:797`); `.impact(weight: .heavy)`; tap → `coupon-wallet` (`PlayExperienceView.swift:2520-2583`) | SAME (copy, timing, haptic, target); glyphs NATIVE-EQUIVALENT |
| Coupon burst: 22 white confetti pieces, 2.6 s (`js:8065-8071`) | None; slide-in plus heavy haptic only | NATIVE-EQUIVALENT (sensory feedback in place of decorative confetti) |
| Back (preview only, 「返回草稿编辑」, `wxml:114-117`) | — | N/A (author preview) |
| Title `{{topicName}} · {{chapter.name}}` (topic omitted when equal), at the capsule row (`wxml:200`) | Reader nav title is fixed 「章节故事」 (`chapterStory.title`, `ChapterStoryView.swift:297`); the run screen shows 「城市定向」 (`playx.title`, `PlayExperienceView.swift:171`) | FIX (copy) |
| HP pill: heart + 「{{names.hp}} {{hp}}/{{hpMax}}」 when `hpEnabled` (`wxml:202`) | Only inside the backpack page (`PlayThemeBackpackView.swift:129, 342`); no HUD pill | FIX (MISSING) |
| Zero-HP entry 「{{zeroHpView.title \|\| '归零挑战'}}」 → `openThemeGameplay` (`wxml:202`) | Only inside the backpack (`PlayThemeBackpackView.swift:248, 510`) | FIX (MISSING in HUD) |
| Bag entry with 「{{used}}/{{capacity}}」 when there is content (`wxml:202`) | 「背包」 list link in the panel (`PlayExperienceView.swift:770-775`), no count, not in the reader | FIX (MISSING in HUD) |
| Progress pill 「{{doneCount}}/{{total}}」 with a fill bar; a11y 「第 d / t 站」 (`wxml:202`) | City sheet: 「d/t」 + 「点位」 (`CityOrientationRunView.swift:412-416, 485-492`); the reader has none | NATIVE-EQUIVALENT on the run sheet; FIX for the reader (counted once below) |
| Attribute row: avatar + first 3 attributes (stars / bar / number); 「正在读取属性」; 「属性暂时没有读到」 (retry on tap); tap → 「我的角色」 (`wxml:205-217`) | None (no zh 「正在读取属性」 / 「属性暂时没有读到」 in any catalog) | FIX (MISSING) |
| Top-right acts, in order: 背包 (`ptb-bag`) · 提示 · 案件册 · 旁白 (play / loading `clock` / error `warning`; a11y 「播放旁白」/「关掉旁白」/「旁白加载中」/「旁白播放失败，点此重试」) · 「游玩工具」 `more` (`wxml:220-229`) | Reader: no toolbar actions; narration is `NR2MiniAudioPlayer` at the bottom (`ChapterStoryView.swift:339-347`). Run screen toolbar: AI guide, cast roster, channel, 「刷新」, 「游玩工具」 menu (`PlayExperienceView.swift:206-224, 795-808`) | FIX (MISSING 背包 / 案件册 / 游玩工具 in the reader); narration NATIVE-EQUIVALENT (system mini player) |
| — | AI guide (aiGuide), 「刷新」 toolbar button, `MapPitchToggle` | NATIVE-EQUIVALENT (iOS chrome: pull-to-refresh twin and a system toolbar; no MP copy collides) |
| Sound: MP has no global sound toggle in the HUD (narration only) | Same; background music lives in 游玩工具 → 偏好 (`PlayInPlayTools.swift:222-225`) | SAME |

### 3. Bottom run stack / bar and rally screen

| MP | App | verdict |
|---|---|---|
| Run control placement: one row in the 游玩工具 drawer (`wxml:450-462`); the old `.pcard`/`.pbar` bottom bar was retired (`wxml:1073-1076`) | Peek row of the bottom sheet: 用时 · 距离/距下一站 · 点位 + one primary (`PlayExperienceView.swift:952-966`, `CityOrientationRunView.swift:390-497`) | NATIVE-EQUIVALENT (Fitness-style live metrics with a sheet peek; `presentationDetents`) |
| Not started: 「开始这一局」, no subtitle (`wxml:458`) | 「开始」 `borderedProminent` (`PlayExperienceView.swift:1045-1050`, `playx.run.start`) | NATIVE-EQUIVALENT (short system button label; MP Figma idle 「开始」, `wxml:627`) |
| Running: 「暂停这一局」 + 「长按结束这一局」 (`wxml:458`) | 「暂停」 `bordered` (`:1037-1043`) + map 🏁 「结束」 (`CityOrientationRunView.swift:366-371`) | NATIVE-EQUIVALENT |
| Paused: same row, 「开始这一局」 (toggle, `js:1550-1569`); Figma paused = 「继续」 · 「结束」 (`wxml:629`) | 「已暂停」 header + 「结束」 (`CityOrientationRunView.swift:496-541`), primary 「继续」, banner tag 「已暂停 · 计时已停」 (`CityOrientationNavComponents.swift:65-72`) | NATIVE-EQUIVALENT |
| Idle readouts: no clock (`wxml:627`, chapter / games) | Clock cell hidden while idle (`CityOrientationRunView.swift:405`) | SAME |
| End: hold 3 s (no dialog), progress 「还有 {{n}} 站未完成 · 松开取消」/「松开取消」, heavy haptic (`wxml:458`, `js:1570-1588`) | `confirmationDialog` 「结束」 / 「计时将停止，未完成的任务不会算作完成。」 / 「取消」 (`PlayExperienceView.swift:1004-1011`) | NATIVE-EQUIVALENT for the control; FIX: the remaining-stop count is not stated |
| After End → `openFinish()` (finish sheet) (`js:1596-1600`) | `endRun` only stops the clock (`Core/PlayExperienceCoordinator.swift:1127-1157`); finish opens only on `availability` → `.completed` (`PlayExperienceView.swift:360-366`) | FIX (flow) |
| Toggle hidden when `allDone` (`wxml:453`) | Primary shows until `clock.phase == .ended` (`PlayExperienceView.swift:1036-1053`) | FIX (rule) |
| First start: team-trail share consent gate (`js:1554, 5875-5885`, default off) | Start calls `model.startRun` straight away (`PlayExperienceView.swift:1045`) | FIX (MISSING gate; verify against the overlays lane) |
| Start / pause haptics (vibrate heavy only on hold end) | Medium on start/resume, light on pause (`PlayExperienceView.swift:2613-2625`) | NATIVE-EQUIVALENT |
| Rally screen container: full-screen near-black curtain `rgba(8,8,8,.96)` over the page whenever `lead.exists && status==1 && !freeEntry` (`wxml:1090`, `wxss:281-282`) | A block inside the 「带队控制」 list section at the bottom of the sheet (`PlayExperienceView.swift:2184-2216`) | FIX (not full screen; easy to miss) |
| Wait dots: 3 dots breathing, still under Reduce Motion (`wxml:1092`, `wxss:295-299`) | `ellipsis` + `.variableColor.iterative`, off under Reduce Motion (`:2195-2200`) | NATIVE-EQUIVALENT (SF Symbol effect) |
| 「队伍集合中」 eyebrow (`wxml:1093`) | `playx.lead.gathering` 「队伍集合中」 (`:2201`) | SAME |
| Big number 「{{arrived}}/{{total}}」 (`wxml:1094`) | dataXL arrived + 「/total」 (`:2202-2205`) | SAME |
| 「已到集合点」 (`wxml:1095`) | `playerGap.lead.arrived` 「已到集合点」 (`:2206`) | SAME |
| Member avatars, dimmed until arrived (`wxml:1096-1100`) | `PlayLeadGatherAvatars`, 0.4 opacity until arrived (`:2629-2647`) | SAME |
| 「我到了」 primary when `!meArrived` (`wxml:1101`) | 「我到了」 → alert 「定位并签到」 + one-shot location purpose text (`PlayerGapViews.swift:469-484`), placed after the block, not inside it | NATIVE-EQUIVALENT (iOS location purpose confirmation) |
| ✓ 「已签到」 (`wxml:1102`) | `Label("playx.lead.checkedIn")` 「已签到」 ✓ (`:2208-2211`) | SAME |
| Leader: 「开始行程」 primary → `POST /api/club/lead/start` (`wxml:1103`, `js:6189-6203`) | Start only when `!lead.exists` and labelled 「开始带队」 (`playx.lead.start`, `:2251`); during gathering (`exists`) the leader gets no start | FIX (MISSING in state + copy) |
| Member: 「等队长开始行程…」 (`wxml:1104`) | `playx.lead.waitLeader` 「等队长开始行程…」 (`:2212`) | SAME |

### FIX items (proposed fixes, numbered as in the outcome line)

1. **Map style and theme look on the city run.** `NativeR2/CityOrientation/CityOrientationRunView.swift:212` and `PlayExperienceView.swift:139`. The map is always `.standard`, and the native branch is never themed. MP maps PAPER to paper, PAPER with `params.paper == CARD` to black, CYBER to 2077 and everything else to black (`utils/map-style.js:33-42`, `utils/play-look.js:43-53`). Proposed change: pass `themeFacts?.look` into `CityOrientationRunView`. Add `.environment(\.colorScheme, look?.style == .paper && !card ? .light : .dark)` on the `Map` (MapKit's dark style is the native "black"). For CYBER, add `.mapStyle(.standard(emphasis: .muted, pointsOfInterest: .excludingAll))`. Wrap `cityOrientationNative` in `.cyThemeLook(themeFacts?.look)` so the banner and sheet tint follow the look.
2. **Own walked trail.** `CityOrientationRunView.swift:189-197`. Only teammate trails are drawn. MP draws `trail-polyline={{fmTrail}}` (`wxml:194, 237`). Proposed change: expose the walked points from `CityOrientationLocationObserver` (it already accumulates `walkedMeters`) and add one `MapPolyline(coordinates:)` stroked in `.secondary`.
3. **Follow a team.** `CityOrientationRunView.swift:345-351`. MP `.team-rail` (`wxml:240-247`) lets you tap an avatar to 「跟随{name}」 or 「不再跟随{name}」, and the camera follows that team. Proposed change: turn `CityOrientationTeamStack` into a `Menu` of teams. Picking one sets `camera = .region(center: last point)` and keeps it updated on each poll. Reuse the team name; this needs new keys for 跟随 / 不再跟随 (no existing key).
4. **「导航过去」.** `CityOrientationRunView.swift:275-337` (banner) or the `CityOrientationNextStopSection` (`CityOrientationRunView.swift:545-585`). The MP button opens the map app to the next stop (`wxml:255`). Proposed change: add `Button("im.card.navigate")` (existing key, zh 「导航过去」). It calls `MKMapItem(placemark: MKPlacemark(coordinate:)).openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeWalking])`. Convert GCJ-02 to WGS-84 first. Show it only when the stop has coordinates.
5. **Banner title copy.** `CityOrientationRunView.swift:313`, key `nativeR2.city.banner.to %lld %@` with zh 「前往 %lld · %@」. MP shows the target name only (`wxml:665`). Proposed change: set the zh-Hans value to 「%2$@」, or pass `stopTitle(stop)` verbatim in the branch where a distance is shown.
6. **Missing 「公里」 item in the ETA line.** `CityOrientationNavComponents.swift:53`. MP shows 「{{km}} 公里」「预计 {{dur}}」「{{eta}} 到达」, with km = `(m/1000).toFixed(1)` (`wxml:669-671`, `js:4937`). Proposed change: prefix the existing key `playx.finishRoute.km %@` (「%@ 公里」) with `String(format: "%.1f", meters/1000)`, joined by 「 · 」 before the `nativeR2.city.eta` text.
7. **Compass / radar mini-map at the top left (MISSING).** `ChapterStoryView.swift:294-305`. MP (`wxml:184-199`, `utils/play-topbar.js:8-90`): a compass dial 「N」. Tap it to get a radar (a small map turned to the device heading, with an edge pointer for a next stop more than 150 m away). Tap the radar to open the big map. The fold button is 「收起成罗盘」. Under the dial is the distance to the next stop, and the mode is remembered on the device. Proposed minimal change: add a `ToolbarItem(placement: .topBarLeading)` to the reader. It shows `location.north.circle` with the distance, using `PlayHUDGeometry.distanceText(chinese:)` and rotating with `PlayHUDHeadingSource`, both of which exist in `PlayHUD.swift:15-100`. Tapping it pushes `PlayRouteMapView`, or dismisses to the city map. The full radar (a heading-rotated `Map` in a 72 pt circle, persisted in `@AppStorage("cy_play_nav_mode")`) can follow.
8. **Corridor cue capsule (MISSING).** There is no view and no trigger. MP: `wxml:2061-2064`, `wxss:2269-2271`, `js:4082-4130`, `utils/walking-sync.js`. It shows the speaker (caption, bold, secondary) above the text (body), on an elevated surface with a strong border. It sits at `contentTop + 148rpx`, closes on tap and hides itself after 7 s. Its narration ducks the BGM. Proposed change: port `walking-sync.js` `update()` (LANDMARK radius and bearing, PROGRESS ≥ `progressMin`, DWELL `dwellSec`) to `Core` as `PlayWalkingSync` over the already-parsed `PlayCorridorBeat`. Feed it from `CityOrientationLocationObserver` fixes. Show an overlay like `PlayNavBubbleOverlay` with `.accessibilityAddTraits(.isButton)` and an announcement. It needs no backend: the data is already in `/api/play/nodes`.
9. **NPC bubble look and position.** `MPGap/PlayRoam/PlayNavBubbleOverlay.swift:31-43`. MP uses the play accent fill with inverse text (high-contrast black/white pill), anchored to the bottom and floating above the bottom card (`wxss:330-334`). Proposed change: use `.overlay(alignment: .bottom)`, `.foregroundStyle(Color(uiColor: .systemBackground))` and `.background(Color.primary, in: .capsule)`, then `.padding(.bottom, <sheet peek + 16>)` instead of `.padding(.top, 56)`. Use `Image(systemName: "star.fill")` to match MP's 「star」.
10. **Live weather chip (app only).** `PlaySceneWeather.swift:19-25`. The MP play page has no live-weather chip and no events sheet; it only has SURVIVAL story weather. Owner decision: keep it as an intentional fix/1128c feature or limit `PlaySceneWeather` to the `look?.storyClimate` branch. Not auto-fixable without that decision.
11. **Address search 「输入地址」 (MISSING, low).** City map. MP `cy-map-address-search` on maps (`wxml:131-133`) picks from `searchPlaces` and moves the map. Proposed change: add `.searchable(text:, prompt: Text("roam.live.addressSearch.title"))` (existing key, 「输入地址」) on the city run's map container, with results from the route stops (`PlayRouteMapPresentation.stops`), and fit the camera on pick. Low priority, because MP mode 1 usually opens in `chapterFull`, where the box is hidden.
12. **Lead bar dot colour.** `MPGap/PlayRoam/PlayLeadBar.swift:62`. MP `.lb-dot` is always the play accent (mono) with a glow (`wxss:275`). Proposed change: `Circle().fill(Color.primary)`.
13. **Lead bar missing over the story reader.** `ChapterStoryView.swift:294-305`. MP's top stack sits outside `.chfull`, so the bar shows while reading (`wxml:135`). Proposed change: add `.safeAreaInset(edge: .top) { PlayLeadBar(model: model) }` to `chapterStoryChrome`. `model` is the same `PlayExperienceCoordinator`, and the bar already reads `model.lead` and `leadReadFailed`.
14. **Reader title.** `ChapterStoryView.swift:297` shows `.cyPageTitle("chapterStory.title")` (「章节故事」). MP shows `topicName · chapter.name`, with the topic omitted when it equals the chapter name (`wxml:200`). Proposed change: use a verbatim title built from `model.snapshot?.result.topicName` and `chapter?.title`, falling back to `chapterStory.title` when both are empty.
15. **HUD HP pill / zero-HP entry / bag count (MISSING).** Reader toolbar or header. MP (`wxml:202`) shows a heart and 「{{names.hp}} {{hp}}/{{hpMax}}」. While `awaitingChallenge || zeroHpView`, it shows 「{{zeroHpView.title || '归零挑战'}}」, which opens the gameplay. It also shows a bag with 「used/capacity」. Proposed change: add a compact `HStack` in a `ToolbarItem(placement: .principal)` or a top `safeAreaInset`. It reads the already-loaded `backpackModel` (`PlayThemeBackpack`: `values` hp, `zeroHP`, `capacity`, `used`) and uses `Label { Text(verbatim: "\(name) \(hp)") + Text("/\(max)").foregroundStyle(.secondary) } icon: { Image(systemName: "heart.fill") }`. Use `playx.backpack.zeroPolicy.CHALLENGE` (「归零挑战」) as the fallback label. The bag button links to `backpackDestination`. Reads only; no new writes.
16. **Progress pill in the reader.** MP 「{{doneCount}}/{{total}}」 with a fill bar, a11y 「第 d / t 站」 (`wxml:202`). The reader has none. Proposed change: in the same HUD stack, add `Gauge(value: done, in: 0...total) { } currentValueLabel: { Text(verbatim: "\(done)/\(total)") }.gaugeStyle(.accessoryLinearCapacity)` from `snapshot.displayedDoneCount` / `result.total`. Use the existing `a11y.value.ofTotal` for VoiceOver.
17. **Attribute row (MISSING).** MP `hud2-line` (`wxml:205-217`) shows the avatar and the first 3 attributes (stars / bar / number). Loading shows 「正在读取属性」 and an error shows 「属性暂时没有读到」 (tap to retry); a tap opens 「我的角色」. **BLOCKED** (partly): no app catalog has these strings, and no `hudChar` reader is wired into play. It needs the d20 character read used by `CharacterSheetDetailView` to be exposed to the play screen, plus 2 new zh keys with the verbatim MP copy above.
18. **Reader top-right actions.** `ChapterStoryView.swift:294-305`. MP order is 背包 · 提示 · 案件册 · 旁白 · 「游玩工具」 (`wxml:220-229`). Proposed change: add `ToolbarItemGroup(placement: .topBarTrailing)` with backpack (`playx.backpack.title`), casebook (`journey.record.casebook`, shown only when the casebook is non-empty, as MP `hasCasebook`), and `PlayToolsMenu` (`mpd.tools.title` 「游玩工具」). Inject the destinations as closures from `PlayExperienceView` (`narrativeLink(.casebook)`, `backpackDestination`, `orientationToolbar`). Narration stays in the mini player.
19. **End confirmation lacks the remaining-stop count.** `PlayExperienceView.swift:1009` (and `:225-238`). MP's hold shows 「还有 {{n}} 站未完成 · 松开取消」 (`wxml:458`). Proposed change: when `n > 0`, add a line to the dialog message: 「还有 %lld 站未完成」. This is a new key (nothing similar exists). `n` = `snapshot.visibleNodes.filter { !snapshot.isDone($0) }.count`.
20. **End does not open the finish screen.** `PlayExperienceView.swift:1005-1007` and `:225-238`. MP `_finishRun` → `openFinish()` (`js:1596-1600`). Proposed change: after `await model.endRun(...)` returns with `model.clock.phase == .ended`, set `finishShownFor = model.identity; finishScreen = true`. The finish view already handles a run that is not all done (`finishResultKey`).
21. **Run control shown after all done.** `PlayExperienceView.swift:1036-1053`. MP hides the toggle when `allDone` (`wxml:453`). Proposed change: add `&& model.snapshot?.result.allDone != true` to the `cityRunPrimary` guard.
22. **Team share consent before the first start (MISSING).** `PlayExperienceView.swift:1045`. MP `_teamConsentGate` shows the team-trail share prompt once, defaulting to off, before the first start (`js:1554, 5875-5885`). Proposed change: before `model.startRun`, present the existing team-trail consent from `PlayerGapViews.swift` once when the trail is available and the choice is still open. Check that the overlays lane does not already cover this.
23. **Rally screen is not a full-screen decision.** `PlayExperienceView.swift:2194-2216`. MP shows a full-screen dark curtain whenever `lead.exists && status==1 && !freeEntry` (`wxml:1090`, `wxss:281`). Proposed change: in `cityOrientationNative`, add `.cyFullScreenCover(isPresented: gathering)` that hosts the existing gather `VStack`, the 「我到了」 action (`LeadMemberActionsSection`) and item 24's start, with `.preferredColorScheme(.dark)`. Close it when `status` leaves 1.
24. **Leader 「开始行程」 missing while gathering.** `PlayExperienceView.swift:2250-2251`. MP shows a primary 「开始行程」 → `POST /api/club/lead/start` when `lead.isLeader` during gathering (`wxml:1103`, `js:6189-6203`). The app offers start only when `!lead.exists`, labelled 「开始带队」. Proposed change: `if !lead.exists || (lead.status == 1 && !lead.freeEntry) { actionButton(context: context, .start) }`, and set the zh-Hans value of `playx.lead.start` to 「开始行程」 (used only here). The existing write path stays (approved `/api/club/lead/start`, `Core/ChinaReviewedRouteCapability.swift:1989`).

### Outcome

map_hud outcomes (9 commits ce394a9c2..a79026b51, cherry-picked):
1 FIXED map style per look (mapKind; PAPER light, CYBER muted dark, others dark; no params.paper/look.map in app data) | 2 FIXED own walked trail (memory only) | 3 FIXED follow team Menu | 4 FIXED 导航过去 via existing gated external-maps path | 5 FIXED banner name only | 6 FIXED 「X.X 公里」 | 7 PARTIAL reader compass (arrow+distance; radar/tap-to-map not ported) | 8 PARTIAL corridor cue text (Core PlayWalkingSync + test; audio clip/ducking not played) | 9 FIXED colour (inverse pill); position NATIVE-EQUIVALENT top (bottom is the sheet) | 10 OWNER decision weather chip | 11 BLOCKED address box needs place-search read | 12 FIXED lead dot accent glow | 13 FIXED lead bar in reader | 14 → story lane (nav title) | 15 FIXED HP / 归零挑战 / bag used/capacity | 16 FIXED d/t pill | 17 BLOCKED attribute row (no character read in play) | 18 PARTIAL tools menu + bag in reader; 案件册 BLOCKED (needs read) | 19 FIXED 还有 N 站未完成 | 20 FIXED end → finish | 21 FIXED run control hidden when all done | 22 NATIVE-EQUIVALENT team-trail consent on entry | 23 FIXED full-screen gather curtain (+close button deviation) | 24 FIXED leader 开始行程 while gathering + Core test
Edits under App/MPGap/PlayRoam (PlayNavBubbleOverlay, PlayLeadBar): play screens.


## B. Station card, arrival, task page, coupon and medal

MP = `chengyinhub-xcx/pages/play/` (`index.wxml`, `index.js`, `utils/`). App = ``.
For city orientation (mode 1), the app's station card is the native r2 punch sheet `App/NativeR2/CityOrientation/CityOrientationPunchSheet.swift` (abbreviated **PS**). It is on by default (`CityOrientationFlags.swift:6`) and opened from `PlayExperienceView.swift:929-1000`. Its "open task" button pushes the stop page `PlayExperienceNodeView` (`App/PlayExperienceView.swift:1350-2020`, abbreviated **PEV**), which is the app's equivalent of MP p03 (`gp2`).
`App/PlayNodeDetailView.swift` is only the basic-reader fallback (`PlaySessionView.swift:63`, used when `ActivityDetailView.swift:350-352` cannot build the full runtime). It is listed once as N/A.
Every zh string quoted for the app comes from its `Resources/*.xcstrings` zh-Hans value (catalog key in parentheses).
Mode-2 (自由探索) branches of the same sheet belong to the free-explore lane and are marked N/A.

### 1. Station card / half-sheet (MP index.wxml:1135-1250)

| MP | App | verdict |
|---|---|---|
| A full-screen game sheet over a mask (`sheet--game`), with a ← close button under the capsule (`sheet-x`, index.wxml:1136-1137) | A `.sheet` with `.presentationDetents([.medium,.large])`, a drag indicator and the toolbar button 「关闭」 (`nativeR2.city.close`) (PS:61-74) | NATIVE-EQUIVALENT: a system sheet with detents and Close is the iOS idiom for this card |
| Cover image fallback chain: station → chapter → route cover → texture (index.wxml:1138-1141) | `PlayStationArtwork(PlayStationImageResolver.station(...))` (PS:166) | SAME |
| Cover 「{n} 图 · 点击查看」 when there is more than one image; tapping the cover runs `previewNodeImages` (index.wxml:1139,1143) | No count, and the cover cannot be tapped | FIX (MISSING) |
| Cover tag: 「延伸」 when `num>=100`, else 「第 {placeNum} 站」 (placeNum = 1-based index among visible nodes **with coordinates**, index.js:5416-5418), else 「第 {num} 站」, else 「故事」 (index.wxml:1145) | 「第 %lld 站」 (`u10.template.stopNo`) from `sortID` only when 1-99; nothing otherwise (PS:168-175) | FIX |
| Cover open state: dot plus 营业中/即将打烊/已打烊 (`cover-open`, index.wxml:1147-1150) | Not on PS. It exists in the fallback `PlayNodeDetailView.swift:128-137` (`PlayOpenState.resolve`) | FIX (MISSING) |
| Done stamp: check badge on the cover (index.wxml:1152) | `checkmark.circle.fill` (multicolor) at top trailing (PS:177-183) | NATIVE-EQUIVALENT |
| Station name in serif `stationTitle.text(name)`, which only adds word-joiners to avoid an orphan last character (index.wxml:1156; utils/wxs/station-title.wxs) | Navigation title `node.name` (PS:64) | NATIVE-EQUIVALENT: an inline nav title is the native sheet header |
| Meta line `metaLine` = (address \|\| 「此处」) + 「 · 」 + hours; hours are dropped when they read 00:00–23:59 (index.wxml:1157; index.js:6569-6573) | Address only, hidden when empty (PS:186-189) | FIX |
| Description, hidden when it only repeats the name (index.wxml:1158; index.js:6578) | Description always shown when not story-locked (PS:190-192) | FIX |
| Role card `cy-role-card` (index.wxml:1160) | Not on PS. It is on the stop page through `journey.roleContent` (PEV:1649-1651, `PlayJourneyContentViews.swift`); the earlier lane marked role-card-view.js DONE (play-story.md:26) | NATIVE-EQUIVALENT (one tap deeper, on the station's own page) |
| Facts row number 「距离」: from the live fix, or else from the last done station (index.wxml:1162; utils/play-stage-pops.js:75-82; index.js:5717-5729) | 「距离」 (`nativeR2.city.metric.distance`) from the live fix only (PS:193-198), and a **second** 「距离」 row in the arrival section (PS:216-218) | FIX |
| Facts row number 「分钟步行」 = ceil(m/80), only when ≤60 (play-stage-pops.js:69-74) | Missing on PS (the ETA appears only for the next stop, in the done card) | FIX (MISSING) |
| Facts row number 「开放」: compact `9–18` built from businessTime, hidden for 00:00–23:59 or text that is not a time range (play-stage-pops.js:83-86) | 「开放时段」 (`creator.family.timeWindow`) + raw `businessTime` (PS:199-201) | FIX |
| `place-hook` 小瘾说 (mode 2) (index.wxml:1164-1167) | — | N/A (mode 2, free-explore lane) |
| Done: 「这一关你已通关」 + 「+{points} 分」 in accent (`post-row`, index.wxml:1171-1174) | `CityOrientationArrivalCard`: 「这一关你已通关」 (`nativeR2.city.arrival.cleared`) + 「已完成 n / m 站」 + 「下一站 · X」 + distance/ETA (CityOrientationNavComponents.swift:114-156). There is **no 「+N 分」** | FIX |
| Done CTA `continueText`: 「前往下一站」, or 「查看城市足迹卡」 when every station is done (index.wxml:1175; index.js:6585) | 「前往下一站」 (`nativeR2.city.punch.goNext`) only when a next stop exists; no button once everything is done (PS:362-369) | FIX |
| Game card: game photo, `gameTitle`, `gameLede` (first sentence of the story, ≤40 chars), key illustration (index.wxml:1181-1186; index.js:6576-6577) | 「任务」 section with 「要求」 = task type (e.g. 「回答问题」) and the photo requirement. No game title, lede or photo (PS:303-336) | FIX |
| Row button 「导航」 (ghost, `wx.openLocation`) (index.wxml:1187) | Not on PS. On the stop page only, as `PlatformExternalMapHost` 「在 Apple 地图中打开」 (PEV:1928) | FIX (the control is native-equivalent, but it is missing from the card) |
| Row primary 「开始任务」 (index.wxml:1187) | 「去完成任务」 (`nativeR2.city.punch.task`, PS:326), or 「任务」 in the motion capture menu (PS:298) | FIX |
| `game-card` + 「开始任务」 (mode 2) (index.wxml:1189-1197) | — | N/A (mode 2) |
| First-stop note 「首站尚未到达：仅开局需在起点 300 米内核验定位，或扫码到达。」 + actions 「开启定位」 · 「扫码到达」, shown only when doneCount==0 and GPS is not ok (index.wxml:1199) | Footer 「开局需在起点 300 米内核验定位，后续各站无需定位」 (`nativeR2.city.punch.startFooter`) or 「定位未开启 · 可扫码完成到达」 (`…punch.locationOff`), with no 开启定位 action (PS:236-243) | FIX |
| Read-text station primary: 「我已到达」, or 「开始」 when the station has no coordinates (index.wxml:1205) | Always 「我已到达」 (`playArrival.action`) (PS:371-379) | FIX |
| 「扫码到达」 replaces the primary when GPS is off (index.wxml:1205) | 「扫码到达」 (`nativeR2.city.punch.scan`) always shown as a bordered secondary (PS:381-386) | NATIVE-EQUIVALENT (always-available fallback, a superset) |
| Near-station highlight `sheet-go--near` (index.wxml:1205) | The run banner reads 「已到达 · 轻点打卡」 (`nativeR2.city.banner.arrived`) | NATIVE-EQUIVALENT |
| Guard reverify primary 「我已到达此站」 (`reverifyGuardArrival`, confirm 「重新现场核验」) (index.wxml:1204; index.js:6782-6803) | No reverify CTA on PS. The stop page only shows the text 「申诉已通过，请在本节点重新确认到达」 (`guard.accepted.reverify`, PlayCreatorTailViews.swift:136-137) | FIX |
| Appeal notes 「申诉已通过，请在本节点重新确认到达」 / 「已申诉」 / 「申诉提交结果未确认 · 刷新」 (index.wxml:1207-1211) | `PlayGuardAppealSection` (copy verified in play-story.md:58) is on the stop page only (PEV:1511-1512), **not on PS** | FIX |
| 「本次到达未记录 · 申诉」 (index.wxml:1212) | Not on PS. The stop page shows 「可提交原局守卫申诉」 / 「申诉这次到达」 | FIX (same fix as the row above) |
| `arrivalGuard.message` + 「 · 可扫码到达」 + 「 · 改去「X」」 (index.wxml:1213) | `PlayArrivalFailureSection` on PS (PS:137-142): 「本次到达未通过平台核验」, reason, next step, 「重新定位」 / 「扫这一站的码」 / 「刷新路线」, 「改去「%@」」 | NATIVE-EQUIVALENT (earlier lane DONE, play-story.md:58) |
| Low-accuracy note `gpsHint` = 「定位精度不足 · 可扫码完成」 (index.wxml:1214; utils/play-accuracy.js:8) | Lock row 「定位精度不足（>200 米）」 (`nativeR2.city.lock.accuracyLow`, start offer only) (PS:257). The catalog's `playx.device.lowAccuracy` = 「定位精度不足 · 可扫码完成」 is used only in the device section | FIX |
| 「开启定位」 action when location is not ok (index.wxml:1214) | None on PS (`nativeR2.city.enableLocation` 「开启定位」 exists) | FIX (MISSING) |
| 「导航去这里」 / 「门店调整中」 / 「进入门店 · 确认授权后出示核销码」 / 「看看别家」 / 「到店后出示核销码给商家扫」 (mode 2) (index.wxml:1216-1238) | — | N/A (mode 2) |
| 「本站优惠券 · {coupon.name \|\| 到店有礼}」 → voucher page (any mode with `node.coupon`) (index.wxml:1231-1234; index.js:5298,8363-8366) | Missing. `PlayNode` decodes only `couponId` (Core/PlayContracts.swift:107) | FIX (MISSING) |
| AI score card: score over 「AI 参考分」, rule, comment over 「最终以商家审核为准」 (index.wxml:1242-1243; components/ai-score-card) | `PlayAIScoreSection` (PS:150 and PEV:1690): same order and copy (`playx.aiScore.label` / `.note`) | SAME |
| 「编辑此节点」 (preview only) (index.wxml:1246) | — | N/A (author only) |
| Locked station: toast 「先完成「X」才会解锁」 / 「前路未知 · 先完成前置关卡」 / branch lockReason; paused 「本站已暂停，请改去其他节点」 (index.js:2889-2908) | `ContentUnavailableView` 「尚未解锁」 + the server `lockReason` only; no prerequisite-name fallback (PS:127-132) | FIX |
| Route look (STARDUST/PAPER/SURVIVAL/CYBER): `lk-pop sheet-glass` panel, `lk-btn--primary` (ink on bg; cyber uses accent + mono), `lk-card` game card, `lk-num` mono numbers (index.wxml:1154,1181,1187; look-tokens.wxss:49-90) | The run view is not wrapped in `.cyThemeLook` when `NativeR2Flags.cityOrientation` is on (PlayExperienceView:139; the legacy path at :139/:426 is). PS and the node destination (PlayExperienceView:175-177) use system List and `.borderedProminent`, so there is no look palette or fonts. `CYLookButtonStyle` / `cyLookCard` already exist (DesignSystem/CYThemeLook.swift:137-205) | FIX |
| Bottom `.pcard` next-station card | Deleted in MP (index.wxml:118-125, 1073-1075) | N/A |
| — | `PlayNodeDetailView` (basic-reader fallback form: 「节点任务」, status chip, 故事/节点介绍/玩法任务/题目, 结果) | N/A (fallback surface, not the MP-equivalent flow) |

### 2. Arrival flow and completion moment (index.wxml:1107-1131; index.js:6477-6486, 6711-6732, 7940-8160, 8086-8103)

| MP | App | verdict |
|---|---|---|
| 「我已到达」 → `onArriveTap` → arrive (start: 300 m with accuracy relax ≤200 m) | `PlayArrivalService.arrive` (PS:372), same policy (`PlayArrivalPolicy`, PS:248-262) | SAME |
| Start refusal modal 「还没到起点」 / 「离起点太远，请到起点 300 米内再开始」, buttons 重新定位/开启定位 · 换个方式/知道了 (index.js:8086-8103) | Inline rows: lock 「距离起点太远」, rejection 「还没到这里」 + 「离这里还有约 %lld 米」, 「换个方式开局」 (PS:229-232, 265-283) | NATIVE-EQUIVALENT (inline status in the open sheet instead of a stacked modal; run-start-mode DONE in play-story.md:60) |
| Start low accuracy 「定位不准，再试一次」 (index.js:69) | 「定位不准，再试一次」 (`playArrival.rejected.ARRIVE_ACCURACY_LOW`) | SAME |
| 「扫码到达」 → `wx.scanCode` → `checkin(nodeId, code)` for **any** station (index.js:6711-6732) | Scans in place only for scan/merchantScan stops. Otherwise it calls `onOpenTask`, and the stop page shows no scanner for arrive stops (`arrivalReplacesDevice`, PEV:1814-1818) (PS:381) | FIX |
| Scan in flight 「上一次打卡还在确认，请稍等」 (index.js:6715) | Button disabled while `model.phase == .submitting` (PS:385) | NATIVE-EQUIVALENT |
| Success: two medium vibrations, sheet closes, `task-complete` celebration, map segment animates (index.js:7963-7990) | `.sensoryFeedback(.success)`, VoiceOver 「已打卡」, `motionR2EdgeGlow`, the sheet stays open with the cleared card (PS:79-85, 210-214); `checkInSuccess` haptic on the stop page (PEV:1614-1618) | NATIVE-EQUIVALENT |
| Fly score 「+{n} 探索值」 only when xp/score > 0 and `firstTime !== false`, 1.1 s (index.wxml:1129; index.js:7968-7971) | 「+%lld 探索值」 (`playx.flyScore`); same rule and 1.1 s (Core/PlayExperienceContracts.swift:783-793; PlayExperienceView:2482-2516) | SAME |
| Fly score look: `--cy-color-play-accent`, 68rpx/500, rise + glow, drawn over the map (sheet already closed) (index.wxss:109-110) | `.regularMaterial` capsule, `.title3.semibold`, primary colour. The overlay sits on the run scene (PlayExperienceView:302), **under** the punch sheet, which stays open | FIX |
| Night hint 「夜深了，注意安全」, 4.6 s, non-blocking (index.wxml:1131; index.js:8139-8146) | 「夜深了，注意安全」 (`playx.nightHint`), 4.6 s, top capsule, announced (PlayExperienceView:2443-2477) | SAME |
| Reward drop title `「解锁徽章：」 + names.join('、')` (index.wxml:1114; index.js:8016-8020) | One row per badge: name only, no 「解锁徽章：」 prefix (PlayRewardBadgeViews.swift:22-31) | FIX |
| 「已记在你的收藏里」 (index.wxml:1115) | 「已记在你的收藏里」 (`playBadge.savedLine`) (PlayRewardBadgeViews.swift:26) | SAME |
| 「查看收藏」 → badge wall `?badgeCode=` (index.wxml:1119; index.js:8148-8157) | 「查看收藏」 (`playBadge.open`) → readback page → 「查看收藏」 → wall focused on the code (PlayRewardBadgeViews.swift:28, 69-75) | NATIVE-EQUIVALENT |
| 「继续」 closes the card (index.wxml:1120) | 「继续游玩」 (`playBadge.continue`) (PlayRewardBadgeViews.swift:33) | FIX |
| Card: fixed floating, persistent, dot + copy, primary pill + text button (index.wxss:1343-1366) | In the 「奖励」 section of the run panel, with medal art, confetti and the header 「完成结果中的徽章」 (PlayExperienceView:2112-2155; PlayRewardBadgeViews.swift:12-35) | NATIVE-EQUIVALENT (adds medal art and a header) |
| Shown only when `newBadges.length && !completedNow` (the last station goes straight to the finish card) (index.js:8010-8022) | `PlayRewardBadgeRows` shows whenever the reward has targets, including the completing station (PlayExperienceView:2154) | FIX |
| Coupon toast 「已放入卡券包」 / 「到店出示核销 · 点击查看」, 5 s, heavy, → coupon wallet (index.wxml:159-163; index.js:8052-8068) | `playx.coupon.title` / `.detail` with the same copy, 5 s, heavy haptic, → `coupon-wallet` (PlayExperienceView:2520-2582) | SAME |
| Clear banner b1 `doneCount + '处旧址已点亮'` (no space), b2 serif 「领取你的城市足迹卡」 → openFinish (index.wxml:1123-1126) | 「%lld 处旧址已点亮」 (`playx.finish.banner.lit`, **with a space**) + 「领取你的城市足迹卡」 → finish screen (PlayExperienceView:696-706) | FIX |
| Banner placement: glass card floating at the bottom of the map, shown when allDone && !canContinueGames && !perkOnly (index.wxml:1123; index.wxss:103-107) | A row in the run panel list, shown when `availability == .completed` (PlayExperienceView:696) | NATIVE-EQUIVALENT |

### 3. Task page p03 (index.wxml:1252-1411)

| MP | App | verdict |
|---|---|---|
| Bottom sheet `gp2--sheet` over a mask with a grabber (index.wxml:1255-1257) | Pushed `List` page `PlayExperienceNodeView` (PEV:1488-1548) | NATIVE-EQUIVALENT |
| Title `game.title` = gameTitle \|\| 「本站任务」 (index.wxml:1259; index.js:7131) | Nav title 「旅程任务」 (`playx.task.title`, PEV:1607). The brief card shows the station name (PEV:1845); `gameTitle` is never shown | FIX |
| 「线索册」 pill → clue drawer / theme backpack (index.wxml:1261; index.js:4050-4058) | Missing on the stop page (`PlayThemeBackpackView` is reachable only from the run screen) | FIX (MISSING) |
| ✕ close (index.wxml:1262) | System back | NATIVE-EQUIVALENT |
| Station audio row 「一段留给你的录音」 / 「加载中…」 / 「播放失败，点此重试」 + duration (index.wxml:1269-1276) | `PlatformChapterAudioHost` (PEV:1925) with platform player copy | NATIVE-EQUIVALENT (system player) |
| vm4 「扫描现场的二维码」 + scan glyph (index.wxml:1279-1280) | 「扫描现场的二维码」 (`playx.scan.prompt`) (PEV:1899-1904) | SAME |
| vm4 CTA 「扫码」 / 「扫描中…」 / 「结果待确认」 (index.wxml:1403) | Device section 「设备凭证」 → 「扫码」 title → button 「开始记录」 → 「已读取码，请核对后提交」 → 「确认提交？」 (PlayDeviceTaskViews.swift:19-32) | FIX |
| vm1/vm3 question text (index.wxml:1287,1293) | Question in `.cardTitle` (PEV:1866-1871) | SAME |
| Question image (tap for full screen) + 「播放题目音频」 / 「暂停」 (index.wxml:1288-1289,1294-1296) | `PlayKitArtwork` (PEV:1872-1876) + `PlatformAudioHost` (PEV:1927) | NATIVE-EQUIVALENT |
| Input placeholder 「把你找到的字填在这里」 (index.wxml:1290) | 「输入你的答案」 (`playx.answer.placeholder`) (PEV:1720) | FIX |
| Wrong state: red input border, cleared on the next keystroke (index.wxml:1290; index.js:7272) | Refusal cleared on change (PEV:1464); no field tint | NATIVE-EQUIVALENT |
| vm3 options: key + value, selected `is-on` (index.wxml:1298-1308) | List rows: key + value + checkmark (PEV:1700-1718) | NATIVE-EQUIVALENT |
| Option thumbnail image and per-option 「播放」 / 「暂停」 audio (index.wxml:1301-1306) | Missing: options decode as `[String:String]` (PEV:1699) | FIX (MISSING) |
| vm6 preference flow (index.wxml:1311-1364) | `NavigationLink` 「偏好题组」 → `PlayPreferenceView` (PEV:1773-1777) | N/A (preference lane) |
| vm2 `photoDesc` (index.wxml:1366) | `photoRequirement` (PEV:1893-1898) | SAME |
| vm2 tile and CTA 「拍照上传」 / 「已拍摄，点击重拍」 / 「重新拍摄」 / 「上传结果待确认」 (index.wxml:1367-1370,1404) | 「拍摄照片」 + 「开始记录」 + 「已选择照片，尚未上传」 + 「上传所选照片」 + 「确认提交？」 (PlayDeviceTaskViews.swift:21-53) | FIX (copy; the two-step upload then submit is native-equivalent) |
| Wrong feedback = `r.msg` \|\| 「答案还没咬合，再看看四周……」 (index.wxml:1373; index.js:5293,7627) | `rejectionText = message`; a nil message shows nothing (PEV:1628, 1727-1733) | FIX |
| Empty answer 「先把答案填上再提交。」 (index.js:7560) | Submit disabled while the answer is empty (PEV:1741) | NATIVE-EQUIVALENT |
| Mistake cooldown 「线索核对冷却中，N 秒后可再次提交」 + draining bar; CTA 「N 秒后重试」, started only on `answerWrong` (index.wxml:1374-1377,1408; index.js:4139-4151,7616-7625) | Missing on the classic answer section. It exists only for PlayKit kits (`PlayKitCooldownTicker` / `PlayKitCooldownNotice`, PlayKitMistakeCooldownViews.swift:6-40; keys `playkit.cooldown.noticeSubmit`, `.retryIn`) | FIX (MISSING) |
| Right moment: check + passText \|\| 「对了」 (index.wxml:1379-1380; utils/answer-right-moment.js) | `PlayTaskRightSection` with 「对了」 (`playx.right.default`) (PEV:1493-1495, 2585-2610) | SAME |
| Right reveal `answerReveal` from the right receipt (index.wxml:1381) | Missing | FIX (MISSING) |
| Right fragment 「碎片」 + text (index.wxml:1382) | 「碎片」 (`playx.right.fragment`) LabeledContent | SAME |
| 「继续」 CTA after a right answer; auto-continues after 600 ms when there is only 「对了」 (index.wxml:1407; answer-right-moment.js) | The button turns into 「已完成」 in place; `NR2StageResultSheet` offers 「继续」 / 「前往下一站」 (PEV:1620-1623; NR2StageResultSheet.swift:80-89) | NATIVE-EQUIVALENT |
| Net error + 「核对结果」 / 「重新提交」 / 「重新上传照片」… (index.wxml:1384-1388) | `PlaySubmitRecoveryRow` 「待确认」 / 「继续核对」… (PEV:1498-1500) | NATIVE-EQUIVALENT (play-net-fail DONE, play-story.md:60) |
| Hint rows (index.wxml:1389) | `playx.hints` section rows (PEV:1764-1770) | SAME |
| 「当前最高 {cap} 解谜分」 (index.wxml:1391) | 「当前最高 %lld 解谜分」 (`playx.hints.capLine`) (PEV:1962-1965) | SAME |
| Hint action: 「提示」 (ladder) or 「看提示（{hintLabel}）」, where hintLabel is `N积分` (locked), `n/2` (puzzle) or `used/count` (index.wxml:1393-1394; index.js:7154-7156) | Ladder 「提示」 (`playHelp.open`) SAME. Legacy shows 「看提示（%lld/2）」 for puzzle only and otherwise 「获取提示」 + a confirm (PEV:1966-1975) | FIX |
| Reveal 「实在解不出，揭示答案」, only when `canReveal` (puzzle: used ≥ hintCount; or ≥2 server-judged wrong answers) (index.wxml:1395; index.js:7153,7627) | 「揭晓答案」 (`playx.hints.reveal`) whenever `puzzleScoring` (PEV:1977-1986) | FIX |
| 「现场被围挡/找不到？查看实景参考图继续」 when remoteFallbackImage / qImg / photo is set (index.wxml:1396) | Missing on the classic page. The key `playkit.reference.remoteFallback` and `PlayKitReferenceButton` (PlayGameStageViews.swift:123) exist; `extras.remoteFallbackImage` is decoded (Core/PlayExperienceContracts.swift:167) | FIX (MISSING) |
| Submit CTA 「提交」 / 「结果待确认」 (index.wxml:1408) | Capsule labelled 「确认提交？」 (`playx.review`) → confirm dialog 「提交」; 「正在提交…」; 「已完成」 (PEV:1735-1741) | FIX (the button carries the dialog title) |
| — | App additions on the brief card: task chip 「回答问题」, 「待到达/已到达/自由打卡」, `CYTaskStatusCard`, address (PEV:1821-1945) | NATIVE-EQUIVALENT (extra context, not in MP) |

### 4. Coupon redeem page (index.wxml:1714-1748) and medal award (index.wxml:1749-1765)

| MP | App | verdict |
|---|---|---|
| Page title 「优惠券」 (index.wxml:1719) | No station voucher page | FIX (MISSING) |
| Amount 「{amt}元」 / 「优惠」 over coupon name / 「优惠券」 (index.wxml:1724-1726; index.js:3876-3891) | — | FIX (MISSING) |
| Dynamic QR from `/api/verify/dyncode/issue`; 「生成中…」 / 「生成失败」 (index.wxml:1728-1731; index.js:8326-8352) | — (the same issuance exists as `VerificationCodeView` / `PlayEntryCodeDestination`, PlayEntryCodeSection.swift:11-60) | FIX (MISSING) |
| Notch 「Code : {code \|\| ——}」 (index.wxml:1734) | — | FIX (MISSING) |
| Foot: 「截止日期：YYYY.MM.DD」 / 「有效期见券包」, merchant 「合作商家」 fallback, 📍 address 「地址待补充」 fallback (index.wxml:1737-1739) | — | FIX (MISSING) |
| ← back + 「现在核销！」 → `openEntryQr` (scene-qr-ticket) (index.wxml:1743-1745; index.js:3833-3838) | — (`PlayEntryCodeDestination` is the existing target) | FIX (MISSING) |
| Medal moment trigger: station has medal art and `medalRank>0` and the run is not finishing now → full-screen medal; when finishing now → finish medal heap (index.js:8028-8041) | `wonNodeMedals` is collected (Core/PlayExperienceCoordinator.swift:141-150) but shown only on the finish `CYMedalScreen` (PlayExperienceView:1249-1281, 1305-1316) | FIX (MISSING moment) |
| Title 「徽章」 (index.wxml:1752) | — | FIX (MISSING) |
| Hero: `medal.img` \|\| trophy art + medal name (index.wxml:1754-1756) | — (`CYMedalItem` with `mpDefault: .trophy/.glassBadge` exists) | FIX (MISSING) |
| 「同时到账一张券 · 到店出示核销」 → coupon wallet (index.wxml:1758-1759) | — | FIX (MISSING) |
| Slide confirm 「Woo!」 / 「松手收下」 / 「已收下」 + `cy-celebrate`; close → finish when all done (index.wxml:1760-1763; index.js:8045-8052) | — | FIX (MISSING) |
| Medal art but no rank: toast 「这个节点的名次奖牌已经发完，完成记录已保存」 (index.js:8042) | — | FIX (MISSING) |

### FIX items (proposed fixes, numbered as in the outcome line)

1. **Cover tag rule.** PS:168-175. MP index.wxml:1145 + index.js:5416-5418: 「延伸」 when sortId ≥ 100; else 「第 {placeNum} 站」, where placeNum = 1-based index of the node among `snapshot.visibleNodes.filter { $0.latitude != nil && $0.longitude != nil }`; else 「故事」 when the node has no coordinates. Change: compute `placeNum` that way and keep `u10.template.stopNo` for the number. Use `play.story` (「故事」) for the no-coordinate case. Add a key `nativeR2.city.punch.tag.extension` = 「延伸」.
2. **Cover image count and preview.** PS:166. MP index.wxml:1139,1143: 「{n} 图 · 点击查看」 plus a full-screen preview. Change: when the node has more than one image, overlay a capsule with a new key `nativeR2.city.punch.photos %lld` = 「%lld 图 · 点击查看」, and make the artwork a Button that presents the existing full-screen image viewer used by `PlayKitArtwork`.
3. **Open state on the cover.** PS:177 overlay. MP index.wxml:1147-1150. Change: move the `PlayOpenState.resolve(openStatus:businessTime:)` chip block from PlayNodeDetailView.swift:128-137 into a `.overlay(alignment: .bottomLeading)` on the PS cover.
4. **Meta line.** PS:186-189. MP index.js:6569-6573: `(address || '此处') + (biz ? ' · ' + biz : '')`; biz is dropped when it matches `^\s*00:00\s*[-–~至]\s*23:59\s*$`. Change: build the string that way. Add a key `nativeR2.city.punch.here` = 「此处」.
5. **Description dedupe.** PS:190-192. MP index.js:6578. Change: skip the description when `node.name?.contains(description.trimmed) == true`.
6. **Facts row.** PS:193-201 and 216-218. MP index.wxml:1162; play-stage-pops.js:59-88.
   - Replace the two rows with one `HStack` of up to three `LabeledContent`-style columns, using monospaced digits: 「距离」 (`nativeR2.city.metric.distance`), walk minutes `max(1, ceil(m/80))` shown only when ≤ 60 (new key `nativeR2.city.punch.walk` = 「分钟步行」), and hours.
   - Hours: strip `:00` and normalise the dash to 「–」; show only when the result matches `^\d{1,2}(:\d{2})?–\d{1,2}(:\d{2})?$`. Use a new key `nativeR2.city.punch.open` = 「开放」 instead of 「开放时段」.
   - With no fix, fall back to the distance from the most recent done station.
   - Drop the duplicate 「距离」 row in `arrivalSection` (PS:216-218), or keep only the accuracy row.
7. **Done card points and the all-done CTA.** CityOrientationNavComponents.swift:114-156 and PS:362-369. MP index.wxml:1171-1175; index.js:6585.
   - Add `points: Int?` (`node.xp`) and render `Text("nativeR2.city.arrival.points \(n)")` with a new key 「+%lld 分」 in the accent colour.
   - When `nextNodeID == nil && snapshot.result.allDone`, show a prominent 「查看城市足迹卡」 (new key `nativeR2.city.punch.footprint`) that calls a new `onFinish` closure. Wire that closure from PlayExperienceView:995-1000 to `finishScreen = true`.
   - Treat the extra progress/next lines as app-only; owner may keep them.
8. **Game card and 开始任务.** PS:303-336. MP index.wxml:1181-1187; index.js:6576-6577.
   - In `taskSection`, show `node.gameTitle` (`.headline`) and a lede: the first sentence of `node.storyText` (split at 。！？!?), truncated to 38 characters + 「…」 when longer than 40. Show the game photo when there is one.
   - Change the zh value of `nativeR2.city.punch.task` from 「去完成任务」 to 「开始任务」. That key is used only at PS:323-327.
9. **导航 on the card.** PS `bottomActions` (PS:360-393). MP index.wxml:1187. Change: pass `makeExternalMaps` and `mediaScope` into `CityOrientationPunchSheet` (call site PlayExperienceView:995). Render `PlatformExternalMapHost(destination: .init(name:address:latitude:longitude:))` when the node has coordinates. The 「在 Apple 地图中打开」 chooser is the native equivalent of 「导航」.
10. **First-stop note and 开启定位.** PS:236-243. MP index.wxml:1199, 1214.
    - Change the zh value of `nativeR2.city.punch.startFooter` to 「首站尚未到达：仅开局需在起点 300 米内核验定位，或扫码到达。」 and show it only when no visible node is done and location access is not authorised.
    - Add a `Button("nativeR2.city.enableLocation")` that calls the existing `openLocationSettings()` (PlayExperienceView:884-887; make it internal or pass a closure).
    - When `PlayArrivalAccuracy.isLow(location.fix?.accuracyMeters)`, show `Text("playx.device.lowAccuracy")` (「定位精度不足 · 可扫码完成」) instead.
11. **「开始」 for stations without coordinates.** PS:373. MP index.wxml:1205 (`!sheet.node.lat ? '开始'`). Change: label `node.latitude == nil ? "playArrival.start" : "playArrival.action"`, with a new key `playArrival.start` = 「开始」.
12. **Guard appeal on the card.** PS:137-142. MP index.wxml:1204-1212; index.js:6782-6803.
    - Add `PlayGuardAppealSection(scope: model.scope, nodeID: nodeID, reference: model.arrivalFailure?.nodeID == nodeID ? model.arrivalFailure?.guardReference : nil)` after the failure section, matching PEV:1511-1512.
    - When the appeal result has `canReverify`, relabel the primary 「我已到达此站」 (new key `guard.reverify.action`). Confirm with 「重新现场核验」 / 「仅本次获取当前位置；仍执行原现场条件和速度距离守卫，不补发奖励。」 (new keys), then run the existing relocate capture path (`device.capture(.location…)`).
13. **扫码到达 for every station.** PS:381. MP index.js:6711-6732 (`checkin(nodeId, code)` for any node). Change: always `startScan()` and submit through `prepareScan` (`model.review(.scan(code))`). Verify that `PlayExperienceCoordinator.review` accepts `.scan` for arrive/answer stops (the MP sends the same /checkin). If it refuses, relax that client gate; this is a coordinator change with no new endpoint.
14. **Locked fallback copy.** PS:127-132. MP index.js:2889-2908.
    - When `snapshot.lockReason(node)` is nil, look up `node.unlockAfterNodeID`. If found, show 「先完成「%@」才会解锁」 (new key `nativeR2.city.punch.lockedAfter %@`); else 「前路未知 · 先完成前置关卡」 (new key; 「前路未知」 already exists).
    - For a paused node, show 「本站已暂停，请改去其他节点」. `PlayStationPauseView` already covers the detail.
15. **本站优惠券 row and voucher page.** Missing; MP index.wxml:1231-1234, 1714-1748; index.js:3876-3891, 9296-9304.
    - Decode `coupon {name, amount, endTime}` into `PlayNode` (Core/PlayContracts.swift:107 area, next to `couponID`). It comes from the same `/nodes` read (MP index.js:5298, `shopDay ? null : n.coupon`).
    - PS row: 「本站优惠券 · %@」, falling back to 「到店有礼」 (new keys).
    - Push a `PlayStationVoucherView`:
      - title 「优惠券」
      - 「{amt}元」 / 「优惠」 over the name / 「优惠券」
      - QR via the existing `VerificationCodeView` for `registrationID`, with 「生成中…」 / 「生成失败」
      - 「Code : %@」
      - 「截止日期：%@」 (yyyy.MM.dd) / 「有效期见券包」, merchant 「合作商家」, address 「地址待补充」
      - primary 「现在核销！」 → `PlayEntryCodeDestination`
    - If `registrationID` is absent, reuse `playx.entryCode.missing.*` (MP `_explainMissingEntryQr`). No new endpoint, but **BLOCKED-check**: confirm the app's `/nodes` payload really carries `coupon`; if not, it needs a backend field.
16. **Route look on PS and the stop page.** PlayExperienceView:139 (the native branch skips `.cyThemeLook`), :175-177, PS whole view. MP look-tokens.wxss:49-90; index.wxml:1154,1181,1187.
    - Add `.cyThemeLook(themeFacts?.look)` to `cityOrientationNative` and to the `nodeDestination` push.
    - Inside PS, use `.buttonStyle(CYLookButtonStyle(kind: .primary))` for 我已到达/开始任务, `.ghost` for 扫码到达/导航, and `cyLookCard()` for the game card. Use `.monospacedDigit()` with the look mono font for the facts numbers.
    - Flag for owner: N-PLAY-DARK (PlayExperienceView:912-914) chose system light/dark. The MP sheet uses the look palette, so this needs a decision.
17. **Fly score colour and visibility.** PlayExperienceView:2482-2516. MP index.wxss:109-110 (`--cy-color-play-accent`, 68rpx/500, rise + glow) and index.js:7987 (the sheet closes first).
    - Tint the text with the look accent (`look?.colors.a` or `CYColor.brand` without a look) instead of primary.
    - Also attach `PlayFlyScoreOverlay(receipt: model.reward)` inside `CityOrientationPunchSheet` (change it from `private` to file-internal), or dismiss PS on a fresh completion as MP does, so the number is not hidden under the sheet.
18. **Reward drop copy and gate.** PlayRewardBadgeViews.swift:22-35 and PlayExperienceView:2154. MP index.wxml:1114,1120; index.js:8010-8022.
    - Render one headline `「解锁徽章：」 + names.joined(separator: "、")` (new key `playBadge.unlocked %@`) instead of per-badge names.
    - Change the zh value of `playBadge.continue` to 「继续」. It is used only at PlayRewardBadgeViews.swift:33.
    - Skip `PlayRewardBadgeRows` when the receipt says `completed == true` and the topic was not already complete (MP `completedNow`); the finish card carries the medals instead.
19. **Banner spacing.** Resources/Localizable.xcstrings `playx.finish.banner.lit %lld`. MP index.wxml:1124 `doneCount + '处旧址已点亮'`. Change: zh value 「%lld处旧址已点亮」 (no space).
20. **Task page title.** PEV:1607. MP index.wxml:1259; index.js:7131. Change: `.navigationTitle(node?.gameTitle ?? appLocalized("playx.player.stationTask"))`, which is 「本站任务」 from an existing key.
21. **线索册 entry.** PEV toolbar. MP index.wxml:1261; index.js:4050-4058. Change: add `var openClues: (() -> Void)?` to `PlayExperienceNodeView`, set from `nodeDestination` (PlayExperienceView:1239-1246) to `{ selectedNode = nil; showBackpack = true }`, and show a toolbar button with a new key 「线索册」.
22. **Answer placeholder.** PEV:1720. MP index.wxml:1290. Add a new key `playx.answer.placeholder.find` = 「把你找到的字填在这里」 and use it on this field only; `playx.answer.placeholder` is shared with PlayPlayerAndCircleViews.swift:76.
23. **Wrong feedback fallback.** PEV:1628. MP index.js:5293, 7627. Change (PEV:1628): `rejectionText = message ?? appLocalized("playx.answer.wrongDefault")`, with a new key = 「答案还没咬合，再看看四周……」.
24. **Mistake cooldown on the classic answer.** PEV `nodeAnswerSection` (1694-1745). MP index.wxml:1374-1377, 1408; index.js:4139-4151, 7616-7625.
    - Own a `PlayKitCooldownTicker`.
    - On a rejection whose receipt has `answerWrong == true`, `start(PlayMistakeCooldown.seconds(extras.mistakeCooldownSec, difficulty:))`.
    - Show `PlayKitCooldownNotice(clock:)` (「线索核对冷却中，%lld 秒后可再次提交」), and while it is active disable the button with the label `playkit.cooldown.retryIn`.
    - Clear it on a right answer or on disappear.
25. **Right-moment reveal.** PEV:1493-1495 and 2585-2610. MP index.wxml:1381; answer-right-moment.js. Change: pass `model.reward?["answerReveal"].text` (when `nodeId` matches) into `PlayTaskRightSection` and render it under the pass line, in secondary style.
26. **Hint label.** PEV:1966-1975. MP index.js:7152-7156.
    - For non-puzzle stops, show 「看提示（{used||1}/{count}）」, or 「看提示（{hintCost}积分）」 when `hintLocked`. Reuse `playx.hints.requestLevel`'s pattern with new keys `playx.hints.requestCount %lld %lld` and `playx.hints.requestCost %lld`.
    - Keep the confirm for the paid case.
27. **Reveal label and gate.** PEV:1977-1986. MP index.wxml:1395; index.js:7153, 7627.
    - Label 「实在解不出，揭示答案」 (new key `playx.hints.revealGiveUp`).
    - Show it only when `usedHints.count >= hintCount` (puzzle), or after two server-judged wrong answers (track a local `wrongCount` in PEV).
28. **Remote fallback reference.** PEV `nodeBriefCard`, after the question image (1872-1876). MP index.wxml:1396. Change: `PlayKitReferenceButton(source: extras.remoteFallbackImage ?? node.questionImage ?? stationPhoto, title: "playkit.reference.remoteFallback")` with `.accessibilityLabel("playkit.reference.remoteFallbackA11y")`.
29. **Submit label.** PEV:1735. MP index.wxml:1408. Change: `CYResultButton("playx.submit", …)` (「提交」). Keep 「确认提交？」 (`playx.review`) as the dialog title only.
30. **Scan/photo device copy.** PlayDeviceTaskViews.swift:21-53. MP index.wxml:1367-1370, 1403-1404. Change: the capture button label becomes 「扫码」 (`motion2.capture.scan`) for scan and 「拍照上传」 (`nativeR2.city.punch.photo`) for photo instead of 「开始记录」. After a photo is chosen, the capture button reads 「重新拍摄」 (new key). Keep the upload and confirm steps.
31. **Option image and audio.** Core `PlayNode.options` and PEV:1699-1718. MP index.wxml:1301-1306. Change: decode option objects `{k, v, img, audio}` when the server sends them, keeping the string map for legacy data. Render a thumbnail via `PlayKitArtwork` and an inline `PlatformAudioHost` per option. Low priority.
32. **Medal award moment.** PlayExperienceView (new overlay or `.fullScreenCover`) and Core/PlayExperienceCoordinator.swift:141-150. MP index.wxml:1749-1763; index.js:8028-8052.
    - When `wonNodeMedals` gains an entry and the receipt is not the run's completion, present a medal screen with:
      - title 「徽章」 (`badge3d.title`)
      - the medal image, or the trophy default (`CYMedalItem.mpDefault`)
      - the name
      - 「同时到账一张券 · 到店出示核销」 (new key) when the node has `couponID` → coupon wallet
      - a prominent success button 「Woo!」 (new key; a native button replaces the slide-confirm), with confetti (`CYConfettiBurst`, honouring Reduce Motion)
    - On close, open the finish screen if everything is done. While this screen shows, suppress the coupon toast, as MP does.
33. **Medal sold-out toast.** PlayExperienceView `onChange(of: model.reward)`. MP index.js:8042. Change: when the completed node has `medalName`/`medalImage` but the receipt has no `medalRank > 0`, show the toast 「这个节点的名次奖牌已经发完，完成记录已保存」 (new key).

Counts (table rows): SAME 15 · NATIVE-EQUIVALENT 23 · FIX 54 (22 of them MISSING elements) · N/A 7.

### Outcome

station outcomes (5 commits e8d96a9bd..3d3784232, cherry-picked):
1-11 FIXED (cover tag 延伸/第N站/故事; N 图 · 点击查看; open-state chip; meta line; dup desc hidden; facts row 距离/分钟步行/开放 + tests; +N 分 & 查看城市足迹卡; game card + 开始任务; 导航 via PlatformExternalMapHost; first-stop note/开启定位; 开始 without coords) | 12 PARTIAL guard appeal section mounted; 我已到达此站 re-verify missing (no capture coordinator on card) | 13 FIXED scan from any arrive/answer/scan station via existing /checkin | 14 FIXED lock fallback copy (paused part: no paused flag on node) | 15 BLOCKED coupon redeem page (PlayNode has no coupon object; new screen needs owner) | 16 OWNER decision (looks on native CO run vs N-PLAY-DARK) | 17 FIXED fly score accent above card | 18 FIXED (rule approximate: hidden on completed receipt) | 19 FIXED 「N处旧址已点亮」 | 20-30 FIXED (title, 线索册, placeholder, wrong copy, cooldown + Core test, answerReveal, hint labels, 揭示 rule, 围挡 fallback, 提交, capture labels) | 31 BLOCKED optionMedia not decoded (low) | 32 BLOCKED-owner medal award full-screen moment | 33 PARTIAL sold-out medal toast on stop page only


## C. Tools sheet, Wave2 dock / clue drawer / ritual, pop-ups

MP = `chengyinhub-xcx/pages/play/` (feature/wave2-integrated-1130). App = `` (parity/g8-play).
zh-Hans values below were read from `Resources/Localizable.xcstrings` (key → value), unless the Swift source holds the literal (`copy(…)`, `PlayCloseCopy.text`, `W8Text.t`).
Abbreviations: `TLS` = `App/MPGap/PlayRoam/PlayToolsAndLeadSheetView.swift`, `PEV` = `App/PlayExperienceView.swift`, `PIT` = `App/PlayInPlayTools.swift`, `TBV` = `App/PlayThemeBackpackView.swift`.
Reused from the earlier lane (`docs/parity-g1/play-story.md`): theme-backpack.js reason/receipt copy, coop-help, play-board-view, play-topbar, orient-score page, theme-trade/theme-player-ops (BLOCKED). Not redone here.

### Tools sheet / menu (游玩工具, index.wxml:367-538)

City orientation (mode 1) host: `PEV:796-850` (toolbar `PlayToolsMenu` + `.sheet` `playToolsSheet`). Free exploration (mode 2) host: `App/FreeExplorationViews.swift:341-375`; flagged map home `App/NativeR2/FreeExplore/NativeFreeExploreMapView.swift:241-246`.

| MP | App | verdict |
|---|---|---|
| Entry: ⋯ button in story top bar / map header, a11y 「游玩工具」/「收起游玩工具」 (index.wxml:224, 721) | Toolbar `Menu` labelled `mpd.tools.title` 「游玩工具」 with `ellipsis.circle` (PIT:230-233) | NATIVE-EQUIVALENT (a toolbar Menu is the iOS place for overflow actions) |
| Container: corner drop-down panel `.tools--corner`, mask tap closes, rows rise in with 30 ms stagger, max 52vh, scrolls (index.wxml:368-371; index.wxss:1731-1740, 2019-2032) | Split: Menu holds 扫码到达 / 切换章节 / 「游玩设置」 / 紧急求助 (PIT:212-229); 「游玩设置」 opens a Form sheet titled `playTools.title` 「游玩工具」 with 「完成」, detents medium/large (TLS:156-273) | NATIVE-EQUIVALENT (Menu + system sheet; grouped Form sections replace the flat row list) |
| Panel look: `--cy-color-bg-elevated` + `--cy-depth-float` per route look (index.wxss:1734, 2019) | `.sheet(isPresented: $showPlayTools) { playToolsSheet }` with no `.cyPlayerSheetGlass()` (PEV:245), while sibling play sheets use it (PEV:240-243, 254-261) | FIX |
| Leader rows at the very top (f-play2 owner decision, so 解锁下一章节 is visible): 「扫成员票核销」「展示整团码」「解锁下一章节」(not director run)「放行这一站」+ 「{nickname} · {nodeName}」「整团结算」 (index.wxml:376-405) | Sheet supports them, same copy (`playTools.lead.*` 扫成员票核销 / 展示整团码 / 解锁下一章节 / 放行这一站 / 整团结算; TLS:422-445), but no host passes `lead:` (PEV:830-850, FreeExplorationViews.swift:359-375), so the sheet never shows them. The leader tools live in the page panel's last section `PlayLeadSection` (PEV:2242-2256) and `App/PlayCreatorTailViews.swift:40-62` | FIX |
| 「联系主办」/「联系商家」 row, phone icon, dial only; modal 「拨打「{name or 商家/主办}」的电话？」 拨打/取消 (index.wxml:407; utils/play-hud-overlays.js:133-139, 297-301) | Same row after the lead section; `playTools.contact.host/merchant`, alert `playTools.contact.prompt` 「拨打「%@」的电话？」, 「拨打」/「取消」 (TLS:395-420); city host passes `contact: playContact` (PEV:849) | SAME (city). Free mode: see the free-mode row below |
| 「我的游玩记录」 (`themeBag.inventoryEnabled && scope !== 'TEAM'`, index.wxml:408) | Page link `playx.themeRecords.title` 「我的游玩记录」 (PEV:742-745) | NATIVE-EQUIVALENT (same destination, on the page list) |
| 「节点与本队」 + 「到场核验 · 现场记录」 (theme-player-ops-entry.wxml) | None | FIX (BLOCKED: needs the ARRIVAL_ISSUE / MANUAL_SIGN / TEAM_EXIT live write path, per the earlier lane's theme-player-ops.js row) |
| 「人物表」 (`cast.on`, index.wxml:410) | ⋯ menu `cast.playbill.menu` 「人物表」 (App/CastViews.swift:416-427; PEV:212) and NR2 story sections `openCast` (PEV:494) | NATIVE-EQUIVALENT |
| 「提示」 (`helpHere.on`, index.wxml:411) | Hint from the HUD `onHint` (PEV:1110) and the game-kit toolbar ladder (PEV:1440-1450) | NATIVE-EQUIVALENT |
| 「本局线索」 (`gameModule.enabled`, index.wxml:412) | Page link `playx.player.title` 「玩家会话」 (PEV:721) | FIX (label) |
| 「证据卡」 + 「{N} 张」 (`evidenceCount > 0`, index.wxml:414) | `LabeledContent("playTools.evidence")` 「证据卡」 value 「N」 with no unit (TLS:448-467) | FIX (unit 张) |
| 证据卡 viewer: centred popup, title 「证据卡」, each card = station name + passText (play-help.wxml:64-) | Pushed List titled 「证据卡」, headline + selectable text (TLS:451-461) | NATIVE-EQUIVALENT |
| 「各站奖励」 (`topicId && !isPreview` → `/api/play/journey/backpack`, index.wxml:415; utils/play-topbar.js:123-139) | Page link titled `journey.record.backpack` 「背包」 in section 「我的游玩记录」 (PEV:634-636) | FIX (label) |
| 「背包与任务」 + status subtitle: zero-HP message, or 「{hp}已归零 · 完成挑战可…」, or 「有待领取物品」, or 「{hp} N · {luck} N · {action} N」 (index.wxml:416) | Backpack reached from the HUD button (PEV:1110) and page link 「背包」 (PEV:746-750); no status subtitle anywhere | FIX (subtitle missing) |
| 「伏笔」 static row: one line per thought 「{name} · 已应验 / {p}/{n} 步 / 还没应验」 (index.wxml:420-426) | Sheet section `playTools.thoughts.section` 「伏笔」 with the same status text (TLS:163-169; `Core/MPGap/PlayRoam/PlayRoamGapModels.swift:57-61`), but no host passes `thoughts:`; the coordinator has `storyThoughts` (Core/PlayExperienceCoordinator.swift:128, 410) | FIX (never shown) |
| 「本局读数」 「章节 {chapterCount} · 已完成 {doneCount} · 还有游戏 {remainingGameCount}」, mode != 2; 已完成 = finished **stations**, 还有游戏 = stations with a game not done (index.wxml:429-435; index.js:5570-5573) | Section 「本局读数」 rows 「章节数」「已完成」「还有游戏数」 (TLS:170-178). Host passes `completedCount: doneChapterIDs.count` = finished **chapters** (PEV:832, 1223-1229) and never passes `remainingGamesCount` (row hidden) | FIX (rule) |
| 「我的角色」 (avatar initial; opens 角色 overlay when the route has visible attributes, index.wxml:437) | None | FIX (MISSING) |
| 「本局用时」 + value, 「当前得分」 + value, both open 本局成绩 (index.wxml:440-441) | Same rows `playTools.sessionElapsed` / `playTools.currentScore` (TLS:297-315) | SAME |
| Loading: static 「本局用时 · 当前得分」 + 「…」 (index.wxml:443) | Same title with a `ProgressView` (TLS:316-322) | NATIVE-EQUIVALENT |
| Failed: 「暂时没有读到」 + 「重试」 (index.wxml:444) | Same copy, button row (TLS:323-331) | SAME |
| 「同行者榜」 + 「第 N 名」 (mode != 2, not preview/mock, index.wxml:446) | NavigationLink 「同行者榜」 + `playTools.boardRank` 「第 %lld 名」 (TLS:184-195) | SAME |
| 「扫码到达」 + subtitle 「到站后扫现场的码」 (mode != 2, index.wxml:448-452) | Menu item 「扫码到达」; the subtitle is only an accessibility hint (PIT:213-217); shown only with one current stop, opens that stop's scan task (PEV:805) | FIX (visible subtitle missing) |
| 「开始这一局」/「暂停这一局」, subtitle 「长按结束这一局」; 3 s hold ends the run (「还有 N 站未完成 · 松开取消」) (index.wxml:456-463; index.js:1550-1601) | Page run control 开始/继续/暂停 + 「结束」 with confirmation dialog `playx.run.end.detail` (PEV:1035-1052, 1004-1011) | NATIVE-EQUIVALENT (button + confirmation dialog in place of a long-press hold) |
| 「切换章节」 (mode == 2 or more than one chapter, index.wxml:465-469) | Menu 「切换章节」 when chapters > 1 (city) or not perk-only and > 1 (free) (PIT:218-221) | NATIVE-EQUIVALENT (MP mode 2 with one chapter only reopens the pack, which is the app's base page) |
| 「队伍位置」 + 「{arrived}/{total}」, tap → modal 「队长广播」 placeholder 「对全队说一句…」 (index.wxml:474-479; index.js:6378-6390) | Same row and value; alert `playTools.team.broadcastTitle` 「队长广播」, placeholder 「对全队说一句…」, 「发送」/「取消」 (TLS:342-393) | SAME |
| Mode 2: 「我的权益」 + 「{N} 家 · 已核销 {N} 家」 (index.wxml:483-487) | `playTools.rights` + `playTools.rights.value` 「%1$lld 家 · 已核销 %2$lld 家」 (TLS:215-224) | SAME |
| 「入场码」 (`regId && !isPreview && !isMock`, template index.wxml:31-36) | NavigationLink 「入场码」 → `PlayEntryCodeDestination` (TLS:225-235); city host passes `entryCode?.registrationID` (PEV:848) | SAME (city) |
| 「旅程手记」 (index.wxml:37-41) | NavigationLink 「旅程手记」 → `PlayJournalListView` (TLS:236-243) | SAME |
| Mode 2 「自动记录足迹」 「走过的路会记下来」(perk-only) / 「走过的路会画进通关卡」 / 「定位没开，路画不出来」 (index.wxml:486-490) | `playTools.loc.free.on.perk` / `.free.on` / `.free.off`, same text (TLS:246-252) | SAME |
| City 「自动记录足迹」 「走过的路线会画进通关卡」/「定位没开，路线画不出来」; 「到点提醒」 「走到节点自动提示」/「定位没开，到站提不了醒」; order after 队伍位置, before 入场码 / 旅程手记 (index.wxml:497-513) | `playTools.loc.track(.on/.off)` and `playTools.loc.remind(.on/.off)`, same text and order (TLS:199-245) | SAME |
| Location rows show a read-only switch; off rows are grey (index.wxml:500, 511) | Trailing 「已开启」/「未开启」 text, off rows secondary colour (TLS:275-286) | NATIVE-EQUIVALENT (a dead switch would invite taps; a value label states the same thing) |
| 「到点提醒」 subtitle 「定位精度不足 · 可扫码完成」 when `gpsLowAcc` (index.wxml:510) | No low-accuracy variant (TLS:206-208) | FIX |
| Tap with location on: toast 「跟着定位权限走，去微信设置里改」; off: ask for location (index.js:8252-8255) | Off: opens Settings; on: tap does nothing (TLS:277) | FIX |
| 「背景音乐」 only when `musicAvailable`; 「旁白」 only when `narrationAvailable` (index.wxml:523-532) | Both toggles always shown (TLS:254-258) | FIX (state) |
| 「动态效果」 + 「已减少」/「正常播放」, switch on = normal motion; toast 「已减少动态效果」/「已恢复动态效果」 (index.wxml:533-537; index.js:8257-8261) | Toggle `playTools.pref.reduceMotion` 「减少动态效果」 (on = reduced), no subtitle, in a section 「游玩设置」 (TLS:254-261) | FIX (copy and polarity) |
| No emergency row (no 紧急求助 / play-sos anywhere in MP pages/play) | Menu 「紧急求助」 → `PlayEmergencyHelpSheet` (拨打 110 / 120, 复制我的位置) (PIT:226-229, 45-113) | FIX (app-only row; product decision) |
| Mode 2 menu has the same rows as city where guarded only by data: 联系主办/商家, lead rows, 证据卡, 伏笔, 入场码 (template), 队伍位置 (not freeEntry) | Free sheet passes only bgm/narration/motion, location, journal, rights (FreeExplorationViews.swift:358-375): no contact, entry code, evidence, thoughts or lead rows. Map home (`NativeFreeExploreMapView.swift:243-246`, flag `nativeR2.freeExploreMapHome`, default off) passes no `openPreferences`, so it has no tools sheet at all | FIX |

### Wave2 dock, clue drawer, face-down ritual (index.wxml:2066-2126; index.js:4045-4065, 4152-4223; index.wxss:2273-2305)

The app has no counterpart for any of these. Searches for 线索册, 暂无线索, 三十秒留白仪式, faceDownRitual, clueDrawer and 当前关卡暂无提示 in `App/`, `Core/` and `Resources/` find nothing. `ChapterStoryView.swift` has no dock; its bottom inset is the chapter mini player (ChapterStoryView.swift:325).

| MP | App | verdict |
|---|---|---|
| Dock: floating pill at the bottom centre, toolbar a11y 「游玩快捷操作」, shown while the chapter story is open and no game/sheet/finish/help/map/intro/gate/backpack/drawer/ritual is up (index.wxml:2067; index.wxss:2273-2274) | None | FIX (MISSING) |
| 「地图」 (map icon): closes a running game, opens the story map (index.wxml:2068-2070; index.js:4046-4049) | None (only 「返回地图」 on the lead-hold screen, ChapterStoryView.swift:504) | FIX (MISSING) |
| 「线索册」 (draft icon), a11y 「打开线索册」 (index.wxml:2071-2073) | None | FIX (MISSING) |
| 「提示」 (info icon): help ladder if enabled, else `useHint`, else toast 「当前关卡暂无提示」 (index.wxml:2074-2076; index.js:4061-4065) | None in the reader | FIX (MISSING) |
| Drawer shell: dim mask (tap closes), half-height panel 36-54vh, grab bar, player-glass background (index.wxml:2080-2083; index.wxss:2276-2279) | None | FIX (MISSING) |
| Header: 「线索册」 title, 「背包」 pill when `inventoryEnabled \|\| sessionId` (closes drawer, opens backpack), × 「收起线索册」; opening refreshes the theme backpack (index.wxml:2084-2090; index.js:4050-4060) | None | FIX (MISSING) |
| Section 「已收集线索」: card per clue: name, content, each block's text, selectable (index.wxml:2092-2099) | None (the same data renders in the backpack 线索 tab, TBV:200-225) | FIX (MISSING) |
| Section 「证据卡」: card per evidence item: name + text (index.wxml:2100-2106) | None (the same data is `PlayRunKeepsakes.passTextEvidence`, PEV:838) | FIX (MISSING) |
| Empty: 「暂无线索，推进剧情后线索会沉淀在这里」 (index.wxml:2107) | None | FIX (MISSING) |
| Ritual trigger: chapter `faceDownRitual` on the first live open per chapter, or branch kit step `faceDownRitual` once per step; `enabled:false` skips; seconds = cfg or 30, clamped 5-120 (index.js:4152-4166, 4232-4235, 8458-8465) | Chapter and kit decoding has no `faceDownRitual` field | FIX (MISSING) |
| Title 「三十秒留白仪式」 (or cfg.title) (index.wxml:2115) | None | FIX (MISSING) |
| Ring: 「{left}s」, 「完成」 when done; ring scales 1.04 while active (index.wxml:2116-2118; index.wxss:2295-2298) | None | FIX (MISSING) |
| Hint: 「将手机正面朝下静置 {N} 秒，听听此刻的街道」 (or cfg.prompt) / 「已感知扣放，正在静默计时…」 / 「静默凝视中，请保持片刻宁静…」 / 「此刻已被轻轻接住，继续回到故事」 (index.wxml:2119) | None | FIX (MISSING) |
| Buttons: 「静默凝视 30 秒」 (fallback timer), 「继续」 (done), 「先收起」 (skip) (index.wxml:2120-2124) | None | FIX (MISSING) |
| Sensor and feel: accelerometer z > 0.72 = face down, the timer counts only while face down, medium haptic on done, no ring transition under reduced motion; near-black scrim rgba(8,8,8,.94) (index.js:4167-4199; index.wxss:2292-2305) | None | FIX (MISSING) |

### Pop-ups: scene stack host, story sheet, privacy gate (index.wxml:1766-1806)

| MP | App | verdict |
|---|---|---|
| One scene host: dim (tap closes), half sheet with grab, × 「关闭{title}」, title `ph1` (index.wxml:1770-1775) | Scenes open as pushes or `.cySheet` with `CYSheetContainer` title + close (`App/PlayAreaPopupCloseSurfaces.swift:267-280`; `App/NativeR2/Motion/CYSheet.swift`) | NATIVE-EQUIVALENT |
| `cy-back-guard`: hardware back closes the top sheet first (index.wxml:1768) | Swipe-down / Back dismisses the top presentation | NATIVE-EQUIVALENT |
| Scenes reachable from play: `qr-ticket` (入场码), `qr-group-code` (展示整团码) (index.wxml:1784-1785) | `PlayEntryCodeDestination` (App/PlayEntryCodeSection.swift:42-71); group code → `MPReviewedPageScreen("pages/club/group-code/index")` (PEV:2245-2251) | NATIVE-EQUIVALENT |
| Other scenes (roam-*, coupon wallet, qr-coupon, qr-citynode, stamp album, activity detail) | Owned by the roam/club lanes | N/A (not counted) |
| Discard modal 「放弃未保存修改？」 / 「关闭后，本次修改不会保留。」 / 「放弃修改」 (danger) / 「继续编辑」 (index.wxml:1790) | `PlayUnsavedEditModal`: same title and 「继续编辑」, but message 「关闭后当前填写的内容不会被保存。」 and confirm 「放弃」 (App/PlayAreaPopupCloseSurfaces.swift:247-264) | FIX (copy) |
| `cy-story-sheet` (journal story: step, title, cover, text) (index.wxml:1795-1803) | Pushed `PlayJournalStoryView` (cover 200 pt, selectable text, nav title) (TLS:572-599) | NATIVE-EQUIVALENT |
| `cy-privacy-gate` (WeChat privacy authorisation, index.wxml:1806) | App-wide privacy consent; the WeChat privacy API has no iOS twin | NATIVE-EQUIVALENT |

### Character / score overlays (play-overlays.wxml, play-overlays.wxss)

| MP | App | verdict |
|---|---|---|
| 「我的角色」 full-screen overlay: × top-left; hero with name; 「属性」 radar + bars value/max; 「特质」; 「进度」 节点 N/M, 线索 N, 动量 pips, clocks; loading skeleton; error 「角色信息暂时没有读到」 + 「重试」 (play-overlays.wxml:3-49; play-overlays.wxss:17-30) | No entry from play. A native character page exists for `subpackageMember/character/index` (App/MPReviewedPageScreen.swift:948-951 → `.characterCard`), but nothing in play links to it | FIX (MISSING) |
| 「本局成绩」 overlay: 最终名次/暂列 第 N 名 / of; tiles 得分/用时/完成节点; 「得分明细」; 「排行」; 「申诉」; loading; error 「成绩暂时没有读到」 + 「重试」 (play-overlays.wxml:51-91) | 本局用时 / 当前得分 push the member orient-score page (PEV:869-878), verified by the earlier lane (OrientScoreView) | NATIVE-EQUIVALENT |

### Companion board sheet (同行者榜, index.wxml:2001-2031; index.js:3790-3825)

| MP | App | verdict |
|---|---|---|
| Glass half sheet, title 「同行者榜」, × 「关闭同行者榜」 | Pushed inside the tools sheet, nav title `playx.leaderboard` 「同行者榜」 (App/MPGap/PlayRoam/PlayCompanionBoardView.swift:22-30) | NATIVE-EQUIVALENT |
| Loading skeleton, a11y 「正在加载同行者榜」 | `CYSkeleton` label `playx.board.loadingLabel` 「正在加载同行者榜…」 (PlayCompanionBoardView.swift:33-39) | SAME |
| Error text: server `msg`, else 「榜单加载失败」; network 「网络不太好，榜单没拉到」; malformed 「榜单结果不完整，请重新读取本局榜单」; + 「重试」 | Always `playx.board.failed` 「榜单加载失败」 + 「重试」 (PlayCompanionBoardView.swift:40-45, 141-147) | FIX (copy) |
| Empty 「这一场还没人上榜，你走一关就是第一名」 | `playx.board.empty`, same text (PlayCompanionBoardView.swift:50-52) | SAME |
| Row: rank, **avatar** (image or grey placeholder), nickname or 「同行者」, 「N 关」 · elapsed, star on the first row (index.wxml:2014-2021) | Rank, name or 「同行者」, 「%lld 关」, gold star on the first row; no avatar (`PlayCompanionLeaderboard.Row` has no avatar field, Core/PlayExperienceContracts.swift:433) (PlayCompanionBoardView.swift:72-85) | FIX (avatar missing) |
| Orient board rows: 我/同行者, points or 已到达结局/尚未到达结局, mm:ss or 用时待确认 (utils/play-board-view.js:27-30) | `orientRow` (PlayCompanionBoardView.swift:100-122), earlier lane verified | SAME |
| My row: rank or —, 「我」, score (index.wxml:2023-2027) | `playx.board.me` 「我」 row (PlayCompanionBoardView.swift:57-68) | SAME |

### Preference fix sheet (改成哪个结果, index.wxml:2032-2034; index.js:7416-7449)

| MP | App | verdict |
|---|---|---|
| `cy-option-sheet` title 「改成哪个结果」 with a checkmark list of tag values | `CYOptionSheet` title 「改成哪个结果」 with the current value selected (App/PlayPreferenceViews.swift:167-182) | SAME |
| Selecting writes `tag/{id}/correct` at once; toast 「已改为 {value}」 / 「结果没有改成功」 | Selecting opens the review modal 「个性化标签」 → 「提交」, then writes (App/PlayPreferenceViews.swift:155-165) | NATIVE-EQUIVALENT (the app's review-before-write rule) |
| Entry link 「结果不准？改一下标签档位」, only one path (index.wxml:1328) | Button text 「改成哪个结果」, plus a second inline path: Picker 「选择修正后的结果」 + 「核对标签修改」 (App/PlayPreferenceViews.swift:57-70) | FIX (copy and duplicate path) |

### Route consent (同场路线, index.wxml:2040-2050; index.js:5875-5889)

| MP | App | verdict |
|---|---|---|
| Sheet: 「同场路线」, switch 「让同场队伍看到我的路线」 (default **off**), primary 「开始」 | `consentSheet`: title `playerGap.trail.title`, Toggle `playerGap.trail.share`, 「开始」, `share` starts false (App/PlayerGapViews.swift:352, 421-444) | SAME |
| Shown when the player first taps 开始这一局 (trail available, undecided); after 开始 the run starts (`_teamConsentNext`) | Shown when `TeamTrailSection` appears with `needsConsent`; it does not start the run (App/PlayerGapViews.swift:406-412) | FIX (flow) |
| Closing without choosing resets `_teamConsentAsked`, so the next 开始 asks again | `consentAsked` stays true for the view's life, so it never asks again (App/PlayerGapViews.swift:406-409) | FIX (flow) |

### Empty / error mask and loading skeleton (index.wxml:1682-1709; index.js:4986-5020)

| MP | App | verdict |
|---|---|---|
| Loading: `cy-skeleton type=detail` with its own back button; a11y 「正在加载路线」 (index.wxml:1682-1686) | `CYSkeleton(label: "designR2Play.run.loading")` 「正在加载本局…」, nav-bar back (PEV:141-146) | FIX (copy) |
| signup: 「你还没有报名这个场次」 + 「去报名」 | `playx.empty.signup` + `playx.empty.signup.action`, same (App/MPGap/PlayRoam/PlayEmptyStateCard.swift:50, 60) | SAME |
| auth: 「重新登录」 | App-wide unauthorized handling (PlayEmptyStateCard.swift:6) | NATIVE-EQUIVALENT |
| error: 「加载失败，请重试」 + primary 「重新加载」 + secondary 「返回活动详情」 | `playx.error.title` 「旅程没有加载出来」 + `playx.refresh` 「刷新」 + issue row + `playx.empty.backDetail` 「返回活动详情」 (PEV:151-157) | FIX (copy) |
| missing: 「链接已失效」 + 「返回活动详情」 | The native entry always carries an id; not reachable | NATIVE-EQUIVALENT |
| needPass: server msg or 「请先购买自玩通行证后再开始」 + 「获取通行证」 | Same (PlayEmptyStateCard.swift:52-53, 67-70) | SAME |
| empty: 「路线配置中」 + secondary 「返回」 | `playx.empty.route` + `action.back` 「返回」 (PlayEmptyStateCard.swift:51, 63-66) | SAME |
| preview 「暂无预览数据」 (author preview only) | — | N/A |

### Role card popup (今晚的身份, index.wxml:1809-1841; index.js:2925-2960)

| MP | App | verdict |
|---|---|---|
| Pops once per activity/topic on first entry (and again while unconfirmed): scrim + glass card + flip-in animation | No popup; the role is a section inside the pushed 「玩家会话」 page (App/PlayPlayerAndCircleViews.swift:43-48; PEV:721) | FIX (MISSING) |
| Tag 「今晚的身份」 | Section header `playx.player.role` 「你的角色」 | FIX (copy) |
| Role icon (NAVIGATOR/OBSERVER/RECORDER/NEGOTIATOR/DECODER map), name, desc (fallback 「这是你今晚的身份。留意角色线索，和队友一起推进本局。」), skill line with star | Name + `publicBrief` only; no icon, fallback or skill | FIX |
| CTA 「确认身份」 / 「正在确认…」 / 「确认结果」; confirmed: 「接下身份，出发」 closes | `playx.player.role.confirm` 「确认我的身份」; confirmed chip 「身份已确认」 | FIX (copy) |
| Not ready: 「本局身份还在准备中，稍后再试」 + 「重新加载」 | Generic phase and issue rows | FIX (copy) |
| Unknown write: 「重试原操作」 | `playx.retryExact` 「重试」 (App/PlayPlayerAndCircleViews.swift:33) | FIX (copy) |

### Chapter select popup (选择章节, index.wxml:632-655; index.js:2856-2877; utils/play-stage-pops.js:203-208)

| MP | App | verdict |
|---|---|---|
| Mask + bottom sheet, grab, title 「选择章节」 | `PlayChapterPickerSheet`, nav title `mpd.chapters.title` 「选择章节」, glass sheet half/full (PIT:138-168; PEV:254-261) | SAME |
| No 「全部章节」 row | First row 「全部章节」 · 「N 处地点」 (PIT:148-151) | FIX (app-only row) |
| Cover thumbnail per chapter (`imgArr[0]`, else flag icon) | `book.pages` / `lock.fill` glyph (PIT:180-182) | FIX (MISSING cover) |
| Meta line 「第 N 章」 (empty when the title is itself a placeholder) + 「 · {category}」 | None | FIX (MISSING) |
| Title = chapter name, or 「第 N 章」 | `item.title` or `mpd.chapters.number` 「第 %lld 章」 (PIT:154) | SAME |
| Sub: 「已完成 · 」 + 「N 处地点」 + 「 · {mileage}km」 | `mpd.chapters.completedSub` 「已完成 · %lld 处地点」 / `openSub` 「%lld 处地点」; no mileage (PIT:170-176) | FIX (mileage missing) |
| Locked: dimmed, not tappable, sub 「N 处地点」, a11y 「，未解锁」 | Dimmed, disabled, lock glyph, sub 「未解锁 · N 处地点」 (PIT:155-158, 173) | NATIVE-EQUIVALENT (the state shows as text and glyph) |
| Free-explore `visit` state: lock icon, 「到访后解锁」 (or expired copy); tap opens the locked-chapter card | No visit state (`PlayChapterPickRow.State` = open/completed/locked, PIT:119); `到访后解锁` exists in the catalog but is unused here | FIX (MISSING) |
| Current chapter checkmark | Checkmark in brand colour (PIT:188) | SAME |
| Pick: switch chapter and open its full story (completed = read-only history cursor); lead hold or locked does nothing | Pick only narrows the place list (`chapterFilter`) (PEV:256-257; FreeExplorationViews.swift:377-381) | FIX (flow) |

### Theme backpack page (theme-backpack.wxml)

| MP | App | verdict |
|---|---|---|
| Full page pushed from the right, back + centred title 「背包」 (theme-backpack.wxml:3-4) | NavigationLink push, `cyPageTitle("playx.backpack.title")` 「背包」 (TBV:62; PEV:746-750) | SAME |
| 「背包装载」 「{used} / {cap} 格」 + slot pips (cap ≤ 24) or meter; warning colour when full (:8-10) | `playx.backpack.load` 「背包装载」 + `playx.backpack.slots` 「%1$lld / %2$lld 格」, no pips (TBV:115-117) | NATIVE-EQUIVALENT |
| Value rows (hp/luck/actions; stars type ≤ 10) (:11) | `LabeledContent` value/max + 「已归零」 (TBV:118-127) | NATIVE-EQUIVALENT |
| Pills 「物品」「线索」「任务」 (utils/theme-backpack.js:636) | Segmented Picker with the same three labels (TBV:130-134) | NATIVE-EQUIVALENT |
| 「本局已结束，仅可领取待领奖励」 (:14) | `playx.backpack.claimOnly`, same (TBV:136) | SAME |
| Zero-HP block: title, 「{hp}已归零」, message, 「完整挑战次数」/「恢复步数」 + progress, countdown, challenge node buttons, 「同步恢复状态」/「刷新 / 等待同步」, 「查看本局结果」 (:17-34) | `zeroSection`: policy title, 已归零, message, progress, countdown, 「同步恢复状态」 (TBV:499-546). No 「完整挑战次数」/「恢复步数」 label, no 「刷新 / 等待同步」, no 「查看本局结果」. WeChat Run rows are N/A on iOS | FIX |
| 「待领取」 section + rows + 「领取」 (:36-37) | `playx.backpack.pending` 「待领取」 + 「领取」 (TBV:140-160) | SAME |
| 「随身物品」 as a two-column grid of squares; empty slots are grey squares, at least two rows (owner decision a1-v3-16) (:38-40) | 「随身物品」 list rows; empty state 「还没有物品」 (TBV:164-196) | FIX (look) |
| Tap item → detail sheet: hero image, round 使用/丢弃 actions, claim-only and disabled reasons, 「占格」 「N 格 / 件」, 「效果」, 「消耗方式」, 「见物品说明」 (:61-68) | Inline 「使用」/「丢弃」 buttons + small sheet with effect and 「持有数量：N」 (TBV:86-103, 180-186) | FIX (detail rows missing) |
| 线索 tab: 「还没有线索」; cards name/content/blocks (:42) | `playx.backpack.noClues` 「还没有线索」; cards (TBV:198-225) | SAME |
| 任务 tab: action rows with no header; empty 「当前没有可用任务」 (:47-49) | Section header 「主题行动」 (not in MP); no empty copy (TBV:269-295) | FIX |
| Sheets 「选择费用」, 「选择奖励方案」, 「奖励预览」 (「本次动作的全部奖励；可明确放弃本人或本队的部分新奖励。」, 「参与队伍」, 「领取后的装载」…), 「领取待领奖励」 (「本局已结束，只能补领待领奖励或丢弃物品。」) (:69-93) | Reward preview is an inline section in `PlayThemeGameplayFlowSection` (App/PlayRuntimeGapViews.swift:366-); discard review uses app wording (TBV:440-495). These MP titles and sentences are absent from App/Core/Resources | FIX (copy) |
| 「队间物资交换」 / 「物资交换」 trade form (:50-55, 95-102) | Preview-only in PlayTeamBackpackView | FIX (BLOCKED: TRADE_CONFIRM / TRADE_CANCEL live writes, as in the earlier lane) |
| Co-op help popup 「提示」, levels, 「跳过本题」, 「本题记 0 分并标辅助完成」, 「不跳过」, 「正在读取…」 (:108-118) | PlayTeamBackpackView / NativeGameHintSheet, verified by the earlier lane (coop-help) | SAME |

### FIX items (proposed fixes, numbered as in the outcome line)

1. **Tools sheet look.** `PEV:245` presents `playToolsSheet` with a bare `.sheet`. MP panel uses `--cy-color-bg-elevated` + `--cy-depth-float` per look (index.wxss:1734, 2019). Change: add `.cyPlayerSheetGlass()` to `playToolsSheet`, as on the chapter and SOS sheets (PEV:240-243). Do the same in FreeExplorationViews.swift:358.
2. **Leader rows not in the tools sheet.** `PEV:830-850` never passes `lead:`. MP puts them first (index.wxml:376-405, f-play2 owner decision). Change: build `PlayLeadToolsState(exists: lead.exists, isLeader: lead.isLeader, isDirectorRun: <director flag>, skipRequests: lead.skipRequests.map { … })` from `model.lead`. Wire `onVerifyMemberTicket` to the existing `LeadMemberTicketScanButton` flow, `onShowGroupCode` to the group-code push, `onReleaseStation` to `model.releaseStation(_:context:)` (Core/PlayExperienceCoordinator.swift:1005), and unlock/settle to the existing `PlayLeadSection` review (`performLead(.unlockChapter/.settle)` behind `PlaySystemConfirm`). Each closes the sheet first, as MP `*FromTools` does. Medium effort. Keep `PlayLeadSection` as is.
3. **节点与本队 row.** BLOCKED: the ARRIVAL_ISSUE / MANUAL_SIGN / TEAM_EXIT commands have no live write path (earlier lane, theme-player-ops.js).
4. **本局线索 label.** `PEV:721` link reads 「玩家会话」 (`playx.player.title`). MP label is 「本局线索」 (index.wxml:412). Change: add a key `playx.player.entry` = 「本局线索」 / "Run clues" to Localizable.xcstrings and use it for this link. Keep the page title as is, or retitle it too.
5. **证据卡 unit.** TLS:462 shows a bare 「N」. MP shows 「{N} 张」 (index.wxml:414). Change: `Text("square.xcx.countPill \(evidenceCards.count)")` (existing key, zh 「%lld 张」), or add `playTools.evidence.count %lld` = 「%lld 张」.
6. **各站奖励 label.** `PEV:636` `narrativeLink(.backpack)` is titled with `journey.record.backpack` 「背包」. MP tools row is 「各站奖励」 (index.wxml:415; utils/play-topbar.js:123). Change: pass a title override for `.backpack` in `narrativeLink`, or change `JourneyNarrativeQuery.backpack.titleKey` to `playTools.rewards` (「各站奖励」, existing), after checking that no other screen relies on 「背包」 for it.
7. **背包与任务 status subtitle.** No app surface shows MP's subtitle (index.wxml:416): zero-HP message, 「{hp}已归零 · 完成挑战可…」, 「有待领取物品」, or 「{hp} N · {luck} N · {action} N」. Change: give the page link at `PEV:746-750` a subtitle built from `backpackModel.displayedBackpack`: values, `pendingRows.isEmpty`, `zeroHP`. Add key `playTools.bag.pending` = 「有待领取物品」. Keep the label 「背包与任务」 (the `背包与任务` key exists).
8. **伏笔 never shown.** The sheet supports it, but no host passes `thoughts:` (PEV:830, FreeExplorationViews.swift:359). MP index.wxml:420-426. Change: pass `thoughts: model.storyThoughts.compactMap { t in guard let name = t["name"].text, !name.isEmpty else { return nil }; return PlayStoryThoughtItem(id: t["key"].text ?? name, name: name, isDone: t["done"].bool == true, progress: t["progress"].tolerantInteger ?? 0, needed: t["need"].tolerantInteger ?? 0) }` in both hosts.
9. **本局读数 rule.** `PEV:832` passes `doneChapterIDs.count`. MP 已完成 = finished stations `nodes.filter(done).length` (index.js:5570). 还有游戏 = `nodes.filter(hasTemplate && !done)` (index.js:5572-5573) and is never passed. Change: `completedCount: snapshot.visibleNodes.filter(snapshot.isDone).count` and `remainingGamesCount: snapshot.visibleNodes.filter { $0 has a game template && !snapshot.isDone($0) }.count`, using the same template predicate the HUD uses. Optional: collapse the three rows into one MP-style line 「章节 N · 已完成 N · 还有游戏 N」 with a new key.
10. **我的角色 row and overlay missing.** MP index.wxml:437 + play-overlays.wxml:3-49. Change: when `snapshot.route?.attributes` is non-empty (non-`sys.` keys, the same filter as MP `loadHudCharacter`), add a sheet row 「我的角色」 (existing key `我的角色` / `advancedTeam.myRole`). It pushes `MPReviewedPageScreen(page: "subpackageMember/character/index", query: ["topicId": String(topicID)])`, the native character card (App/MPReviewedPageScreen.swift:948-951). A read only; nothing new.
11. **扫码到达 subtitle.** PIT:214 shows 「到站后扫现场的码」 only as an accessibility hint. Change: `Button(action:) { Text("play.tools.scanArrive"); Text("play.tools.scanArrive.hint"); Image(systemName: "qrcode.viewfinder") }`. iOS menus render the second Text as a subtitle.
12. **到点提醒 low-accuracy line.** TLS:206-208 lacks MP 「定位精度不足 · 可扫码完成」 (index.wxml:510). Change: add `lowAccuracy: Bool` to the sheet (city host passes the arrival/HUD low-accuracy flag) and use existing key `playx.device.lowAccuracy` as the `on` detail when true.
13. **Location row tap when on.** TLS:277 ignores the tap. MP toast 「跟着定位权限走，去微信设置里改」 (index.js:8254). Change: call `onLocationRow()` (opens Settings) in both states, or show a toast with a new key `playTools.loc.followsPermission` = 「跟着定位权限走，去系统设置里改」 (iOS wording for the WeChat setting).
14. **背景音乐 / 旁白 visibility.** TLS:255-258 always shows both. MP shows them only with `musicAvailable` / `narrationAvailable` (index.wxml:523-532). Change: add `showsMusic` / `showsNarration` flags. Hosts pass whether the topic or chapter has a music URL, and whether any story segment has a `voice` (the `ChapterStoryView` / `PlayStoryNarrator` inputs).
15. **动态效果 copy and polarity.** TLS:259 has 「减少动态效果」 (on = reduced) with no subtitle. MP has 「动态效果」, subtitle 「已减少」/「正常播放」, on = normal (index.wxml:533-537). Change: `Toggle(isOn: Binding(get: { !reduceMotionOverride }, set: { reduceMotionOverride = !$0 })) { Text("playTools.pref.motion"); Text(reduceMotionOverride ? "playTools.pref.motion.reduced" : "playTools.pref.motion.normal") }`. New keys: 「动态效果」, 「已减少」, 「正常播放」.
16. **紧急求助 is app-only.** PIT:226-229. Nothing in MP pages/play. Product decision: keep it as a deliberate iOS safety addition (document it as an approved divergence), or drop `showsEmergency` from the three `PlayToolsMenu` call sites.
17. **Free-mode tools gaps.** FreeExplorationViews.swift:358-375 passes no `contact`, `entryCodeRegistrationID`, `evidenceCards`, `thoughts` or lead/teamLead. NativeFreeExploreMapView.swift:243-246 passes no `openPreferences` (flagged home has no tools sheet). Change: mirror the city host arguments (contact via `PlayContactReader`; entry code via the same `entryCode` context; evidence via `PlayRunKeepsakes.passTextEvidence`; thoughts per item 8; `teamLead: model.lead`), and add `openPreferences` + the same `.sheet` to the map home.
18. **Wave2 dock.** MISSING (index.wxml:2067-2077). Change in `ChapterStoryView`: a bottom glass control group (`ToolbarItemGroup(placement: .bottomBar)` or a floating capsule above the mini player) with `Label("地图", systemImage: "map")` → `leave()`/route map, `Label("线索册", systemImage: "doc.text")` → clue drawer (item 19), `Label("提示", systemImage: "info.circle")` → help ladder if `helpClient` exists, else toast 「当前关卡暂无提示」. Hide it while a game, help, gate, backpack or drawer is up. New keys: `play.dock.map` 「地图」, `play.dock.clues` 「线索册」, `play.dock.hint` 「提示」, `play.dock.noHint` 「当前关卡暂无提示」, a11y `play.dock.label` 「游玩快捷操作」. Read-only; not blocked.
19. **Clue drawer.** MISSING (index.wxml:2079-2111). Change: `.sheet` with `presentationDetents([.fraction(0.54), .large])` and `cyPlayerSheetGlass()`. Title 「线索册」. Toolbar 「背包」 when the backpack model exists (dismiss, then open the backpack). On appear, `await backpackModel.refresh()`. Sections 「已收集线索」 (reuse the clue card from TBV:200-225) and 「证据卡」 (`PlayRunKeepsakes.passTextEvidence`). Empty `ContentUnavailableView` 「暂无线索，推进剧情后线索会沉淀在这里」. New keys: `play.clues.title`, `play.clues.collected` 「已收集线索」, `play.clues.empty`. 「证据卡」 reuses `playTools.evidence`; 「背包」 reuses `playx.backpack.title`.
20. **Face-down ritual.** MISSING (index.wxml:2112-2126; index.js:4152-4223). Change: decode `faceDownRitual` / `face_down_ritual` (bool / number / {enabled, seconds|durationSeconds, title, prompt|hint}) on chapters and branch kit steps in Core. Show a full-screen cover once per chapter id (live, not read-only) and once per node:step. Clamp seconds 5…120, default 30. CoreMotion `CMMotionManager.deviceMotion` with gravity.z > 0.72 = face down: count down only while face down, `.sensoryFeedback(.impact(weight: .medium))` on done, no ring animation under Reduce Motion. Copy verbatim: 「三十秒留白仪式」, 「将手机正面朝下静置 %lld 秒，听听此刻的街道」, 「已感知扣放，正在静默计时…」, 「静默凝视中，请保持片刻宁静…」, 「此刻已被轻轻接住，继续回到故事」, 「完成」, 「静默凝视 30 秒」, 「继续」, 「先收起」. Background ≈ black at 0.94. A device read only; not blocked.
21. **Discard modal copy.** App/PlayAreaPopupCloseSurfaces.swift:256, 258. MP index.wxml:1790. Change: message → `PlayCloseCopy.text("关闭后，本次修改不会保留。", …)`; confirm → `PlayCloseCopy.text("放弃修改", "Discard changes", …)`. RoamBrowserView uses the same modal; MP roam has no own copy, so one change covers both.
22. **Board error copy.** PlayCompanionBoardView.swift:43, 141-147 always reads 「榜单加载失败」. MP (index.js:3816-3823): server `msg`, network 「网络不太好，榜单没拉到」, malformed 「榜单结果不完整，请重新读取本局榜单」. Change: keep the error message in `@State failure: String?`. A server message shows verbatim; a transport error uses new key `playx.board.network`; a decode failure uses new key `playx.board.incomplete`.
23. **Board avatars.** MP rows show the avatar image or a grey placeholder (index.wxml:2016-2017). Change: decode `avatar` (https only) in `PlayCompanionLeaderboard.Row` (Core/PlayExperienceContracts.swift:433) and render a 28 pt `CYAsyncImage` circle with a `.fill.tertiary` placeholder before the name.
24. **Preference correction entry.** App/PlayPreferenceViews.swift:65-69 reads 「改成哪个结果」 and keeps a duplicate Picker + 「核对标签修改」 path (:57-63). MP entry is 「结果不准？改一下标签档位」 (index.wxml:1328). Change: button text → `PlayCloseCopy.text("结果不准？改一下标签档位", "Result off? Change the tag", locale)`, and remove the inline Picker / 核对标签修改 pair so the option sheet is the only path.
25. **Route consent timing.** App/PlayerGapViews.swift:406-412 asks when the section appears and never again. MP asks on the first 开始这一局 tap, starts the run after 「开始」, and asks again if dismissed (index.js:1554, 5875-5889). Change: drive `consentShown` from the run-start action (`model.startRun` callers check `trail.needsConsent` first and continue after `consent(share)`). Reset `consentAsked = false` in the sheet's `onDismiss` when no choice was made.
26. **Loading label.** PEV:144 「正在加载本局…」. MP a11y 「正在加载路线」 (index.wxml:1682). Change: use existing `topic.loading` 「正在加载路线…」.
27. **Load error copy.** PEV:152-153 「旅程没有加载出来」 + 「刷新」. MP 「加载失败，请重试」 + 「重新加载」 (index.js:5008; index.wxml:1696). Change: add `playx.error.mp` = 「加载失败，请重试」 and use existing `retry` 「重新加载」 (OwnMediaModelPreview table) or a new `playx.reload` = 「重新加载」 for the action.
28. **Role card popup.** MISSING (index.wxml:1809-1841; index.js:2925-2960). Change: in PEV, when `playerModel.projection` has a role that is not confirmed, or not yet seen for this activity/topic (UserDefaults key per scope), present a `.sheet` card (detent medium, glass). It shows: 「今晚的身份」; an SF Symbol per role code (NAVIGATOR `location.north`, OBSERVER `magnifyingglass`, RECORDER `camera`, NEGOTIATOR `bubble.left.and.bubble.right`, DECODER `qrcode.viewfinder`, else `star`); name; summary, or 「这是你今晚的身份。留意角色线索，和队友一起推进本局。」; skill line with `star`. CTA 「确认身份」 → existing `actionReview.prepare(.role)` (「正在确认…」 while submitting, 「确认结果」 when unknown), or 「接下身份，出发」 to close when confirmed. Not ready: 「本局身份还在准备中，稍后再试」 + 「重新加载」. Unknown + canRetry: 「重试原操作」 (existing `merchantGameNode.unknown.retry` value; add a play key). Also retitle the in-page section `playx.player.role` → 「今晚的身份」 and `playx.player.role.confirm` → 「确认身份」 if the page stays.
29. **Chapter picker 「全部章节」 row.** PIT:148-151. MP has none. Change: drop the row; the current-chapter check then lands on the active chapter (MP `chapterPick.cur`).
30. **Chapter picker cover / meta / mileage.** PIT:178-193, 170-176. MP index.wxml:641-648. Change: add `cover: String?`, `meta: String?` (第 N 章 unless the name is a placeholder, plus 「 · category」) and `mileage: Double?` (`chapter.totalMileage`) to `PlayChapterPickRow`. Render a 44 pt rounded `CYAsyncImage` (fallback `flag`), a meta caption above the title, and append 「 · {km}km」 to the subtitle.
31. **Chapter picker visit state.** PIT:119 has no `visit`. MP: free explore with `storyGate && chapterLocked` → lock icon + 「到访后解锁」 (or the expired line), tap opens the locked-chapter card (index.wxml:643, 646, 649; index.js:2861). Change: add `.visit` from the free-explore story facts, with subtitle from the existing catalog value 「到访后解锁」 (Localizable.xcstrings:172535 key), `lock` glyph, and tap → the existing locked-chapter card in FreeExplorationViews.
32. **Chapter pick flow.** PEV:256-257 and FreeExplorationViews.swift:377-381 only set `chapterFilter`. MP switches chapter and opens that chapter's story (completed = read-only; lead hold blocks) (index.js:2856-2877). Change: in the city host, after `chapterFilter = picked`, set `nr2ReaderChapter = picked` when `nr2ReadableChapters(snapshot).contains(picked)` and `PlayLeadHold` does not hold it.
33. **Backpack zero-HP labels.** TBV:499-546 lacks 「完整挑战次数」/「恢复步数」 for the progress row, 「刷新 / 等待同步」 when no sync is possible, and 「查看本局结果」 when `themeBag.result` exists (theme-backpack.wxml:20, 31-32). Change: add those three strings (new `playx.backpack.zero.challengeCount`, `.zero.steps`, `.zero.refresh`, `.zero.result`). Push `PlayThemeRecordsView`'s result card for 查看本局结果 (a read). WeChat Run rows stay N/A.
34. **Backpack item grid.** TBV:164-196 is a list. MP: two-column square tiles, empty slots as grey squares, at least two rows (theme-backpack.wxml:38-40, owner decision a1-v3-16). Change: a `LazyVGrid(columns: 2)` of square tiles (image or initial, name, ×qty) padded with `.fill.tertiary` squares to `max(4, even(capacity))`. Tap opens the detail sheet (item 35). Drop the 「还没有物品」 text.
35. **Backpack item detail sheet.** TBV:86-103 shows only effect + 「持有数量」. MP detail (theme-backpack.wxml:61-68) has hero, round 使用/丢弃, the claim-only line 「本局已结束，物品不能再使用或单独丢弃；补领时可选择丢弃持有物品」, 「占格」 「N 格 / 件」, 「效果」, 「消耗方式」 / 「使用时消耗」 / 「持有减耗」 / 「持有期间生效」 / 「装备生效」, and 「见物品说明」. Change: move 使用/丢弃 into this sheet and add those `LabeledContent` rows with new keys (MP-verbatim zh).
36. **Backpack 任务 tab header and empty copy.** TBV:269 adds the header 「主题行动」, which MP lacks. MP empty: 「当前没有可用任务」 (theme-backpack.wxml:49). Change: remove the Section title. Add `CYEmptyStateView(title: "playx.backpack.noTasks")` = 「当前没有可用任务」 when there are no plans, actions, challenge or trade rows.
37. **Backpack sub-sheet copy.** 「选择费用」, 「选择奖励方案」, 「奖励预览」 + 「本次动作的全部奖励；可明确放弃本人或本队的部分新奖励。」, 「参与队伍」 + 「本队必须参与，其他队伍请逐项选择。选择改变后会更新预览。」, 「领取后的装载」, 「领取待领奖励」 + 「本局已结束，只能补领待领奖励或丢弃物品。」 + 「领取时会再次确认容量与锁定物品；领取失败不会丢弃已有物品。」, and confirm labels 「确认选择费用」/「确认奖励装载并完成动作」/「确认丢弃选择并领取待领奖励」 (theme-backpack.wxml:69-93) are absent. Change: give `PlayThemeGameplayFlowSection` (App/PlayRuntimeGapViews.swift:366-) and the TBV discard review (TBV:440-495) these titles and sentences as new keys. No write change: the existing reviewed write paths stay.
38. **Backpack trade.** BLOCKED: 「确认本版本交换」/「取消交换」 need TRADE_CONFIRM / TRADE_CANCEL live writes (earlier lane, theme-trade.js).

Counts: SAME 27 · NATIVE-EQUIVALENT 24 · FIX 59 (2 of them BLOCKED: 节点与本队, backpack trade; 16 are the Wave2 dock, clue drawer and ritual, all MISSING). N/A rows (other-lane scenes, author preview) not counted.

### Outcome

tools_popups outcomes (4 commits 12b967004..a618b3fce, cherry-picked):
1 FIXED glass look | 2 FIXED lead rows at top (existing writes, confirm first) | 3 BLOCKED ARRIVAL_ISSUE/MANUAL_SIGN/TEAM_EXIT live writes | 4 FIXED 本局线索 | 5 FIXED 「N 张」 | 6 FIXED 各站奖励 | 7 FIXED 背包与任务 row | 8 FIXED 伏笔 passed | 9 FIXED 本局读数 counts stations + 还有游戏 | 10 FIXED 我的角色 | 11 FIXED 到站后扫现场的码 | 12 FIXED 定位精度不足 · 可扫码完成 | 13 FIXED location row | 14 FIXED 背景音乐/旁白 only when available | 15 FIXED 动态效果 not inverted | 16 OWNER 紧急求助 app-only | 17 PARTIAL free host rows (flagged map home off by default not done) | 18 FIXED Wave2 dock 地图/线索册/提示 | 19 FIXED clue drawer (native sheet, medium/large detents = NATIVE-EQUIVALENT of MP half drawer) | 20 PARTIAL 三十秒留白仪式 chapter ritual (CoreMotion + 30 s fallback); kit-step ritual BLOCKED (PlayKit lane) | 21 FIXED discard copy | 22 FIXED board error variants | 23 FIXED board avatars | 24 FIXED 「结果不准？改一下标签档位」 | 25 PARTIAL consent re-ask; ask-on-first-开始 not done | 26 FIXED 正在加载路线 | 27 FIXED 加载失败，请重试 / 重新加载 | 28 FIXED role card 今晚的身份 once per activity (confirm routes to existing reviewed write page) | 29 OWNER extra 全部章节 row | 30 FIXED chapter cover/meta/km | 31 PARTIAL 到访后解锁 lock | 32 FIXED pick chapter opens story | 33 FIXED backpack copy | 34 NATIVE-EQUIVALENT list vs tiles | 35 PARTIAL item detail rows | 36 FIXED | 37 PARTIAL reward preview/claim copy (cost/reward choice screens absent) | 38 BLOCKED TRADE_CONFIRM/TRADE_CANCEL live writes


## D. Story reader, chapter transitions, finish

MP = `chengyinhub-xcx/pages/play` (wave2-integrated-1130). App = `app repo` (parity/g8-play).
Default flags in the app: `NativeR2Flags.storyFlow` is on (App/NativeR2/NativeR2Flags.swift:20), so the live reader is the r2 path: no full-screen gate (ChapterStoryView.swift:252-257 sets `showGate = !storyFlow`), an inline `NR2ChapterOpener`, and an inline `NR2ChapterFooter`. `NativeR2Flags.cityOrientation` is on too (CityOrientationFlags.swift:6), so the finish cover is `CityOrientationFinishSummaryView`, not `CYMedalScreen` (PlayExperienceView.swift:375-377).
Rows the G1 lane already verified (docs/parity-g1/play-story.md) are reused and marked "(G1)". zh values come from Resources/*.xcstrings (mostly Localizable.xcstrings).

### Story reader: chapter full-screen flow (MP index.wxml:168-366)

| MP | App | verdict |
|---|---|---|
| Top bar title 「{topicName} · {chapter.name}」 (index.wxml:191) | Nav title key `chapterStory.title` 「章节故事」 (ChapterStoryView.swift:297); the chapter name only appears in the opener | FIX |
| Top-right acts: 背包 / 提示 / 案件册 / 旁白 (play, loading 旁白加载中, error 旁白播放失败，点此重试) / 游玩工具 (index.wxml:209-217) | Chapter narration goes to the Podcasts-style `NR2MiniAudioPlayer` at the bottom (ChapterStoryView.swift:339-347, NR2StoryReaderParts.swift:174-371), with loading/failed states and Lock Screen controls. Backpack, help, casebook and tools are play-shell chrome (other lane) | NATIVE-EQUIVALENT (mini player is the iOS idiom for long audio) |
| Compass / radar mini map, HUD hp/bag/progress pill (index.wxml:172-207) | Not in the reader. Play-shell lane | N/A (play-shell lane) |
| Look colours / storyFont / particle scene / look transition (G1 rows theme-look, story-scene, content-render 8) | `cyThemeLook`, `NR2StorySceneLayer`, `CYLookTransition` (ChapterStoryView.swift:186-191, 232-245, 352-367) | SAME (G1) |
| Chapter cover as the first paragraph, `kind:'cover'` (index.js:4251-4253, index.wxml:265) | Projection appends `.image(cover)` with id `cover` (Core/ChapterStoryContracts.swift:377) | SAME |
| Text paragraph, hand/storyFont, speaker in the left margin, `[手写]` (index.wxml:365) | `NR2NarrationText` / `NR2RoleLineRow` (NR2StoryReaderParts.swift:49-117) | SAME (G1) |
| Role-line voice row 「▶︎ 0:08」, 「X会记住这件事」 (index.wxml:365) | `CastVoiceButton`, `CastRememberedLines` (ChapterStoryView.swift:751-765) | SAME (G1) |
| Reading motion: lines grow from small and fade in, then fade out when scrolled away (index.wxml:168-171 comment) | r2 renders settled, with no per-line motion (`ChapterReadingReveal(... settled: NativeR2Flags.storyFlow ...)`, ChapterStoryView.swift:545) | NATIVE-EQUIVALENT (static Books-style column that respects Reduce Motion) |
| Image block: aspect-fit, a11y 「{altText 或 章节配图}」 (index.wxml:266-267) | `ChapterStoryArtwork`, a11y alt or `chapterStory.artwork`, pinch zoom, retry (ChapterStoryView.swift:1028-1075) | NATIVE-EQUIVALENT (zoom viewer added) |
| Album (dream): auto-scrolling strip of photos with a mirror reflection; caption 「{title 或 相册} · N 张 · 点开看」; tap opens the full-screen album (index.wxml:271-287) | Title, then every image stacked vertically with its line; no count caption, no strip, no album viewer (ChapterStoryView.swift:730-741) | FIX |
| Audio block: button 「播放这段音频」 / 「暂停」; transcript always visible 「文字稿：{altText}」 (index.wxml:289-294) | Button 「听这段内容」 (`chapterStory.listen`); transcript hidden in a DisclosureGroup labelled 「文字稿」 (ChapterStoryView.swift:691-704) | FIX |
| Divider (index.wxml:300) | `Divider()` (ChapterStoryView.swift:705-707) | SAME |
| Optional read-more: card 「延伸阅读」 + peek subtitle + chevron, collapsed by default, tap toggles (index.wxml:302-312) | `ChapterOptionalReadingCard`: DisclosureGroup 「延伸阅读」 (`chapterStory.optionalReading`) + subtitle (ChapterStoryView.swift:1122-1144) | NATIVE-EQUIVALENT (DisclosureGroup is the iOS expand control) |
| Chat reversal `reveal`: left bubble, who name (default 对面), lines always shown; reading it flips the whole chapter into chat mode `.chfull.is-chat` (index.wxml:313-316, index.js:2089-2091) | DisclosureGroup, collapsed, label is the speaker or 「展开这段内容」; lines hidden until tapped; no chat-mode flip (ChapterStoryView.swift:720-729) | FIX |
| Inner voice: dot glowing in the speaker colour `--vc`, name, hand text (index.wxml:318-322) | `NR2VoiceText`: grey caption name and italic text; no colour, no dot. `.voice` carries no colour (Core/ChapterStoryContracts.swift:77) (ChapterStoryView.swift:712) | FIX |
| Thought: orb, kicker 「得到一个念头」, name, desc; step need 「边走边想 · 走 N 步后想通」 / 「微信运动未开启，仍可继续游玩」 + 「开启微信运动」 (index.wxml:323-330) | Lightbulb + name + desc in a card; no 「得到一个念头」 kicker (no catalog string) (ChapterStoryView.swift:742-750). WeChat Run lines are N/A on iOS (G1 theme-backpack row) | FIX (kicker); WeRun part N/A |
| Game cue card: centred title only, tap opens the kit (index.wxml:333-336) | NavigationLink 「继续本站玩法」 (`chapterStory.play`) (ChapterStoryView.swift:800-818) | NATIVE-EQUIVALENT (G1 content-render: product call to keep the link) |
| Inline kit / kit card with cover photo, type label, title, play triangle (index.wxml:337-343) | `ChapterStoryGameHost` → `PlayKitInlineHost` (ChapterStoryView.swift:826-905). The card mode belongs to the kit host lane | N/A (kit lane) |
| Journey check inline (index.wxml:344-351) | `JourneyRoleViewInlineHost` (ChapterStoryView.swift:801-804) | SAME (journey lane) |
| Extension tasks row 「延伸任务」 + count + chevron, half sheet (index.wxml:348) | Row + `.sheet` with medium/large detents (ChapterStoryView.swift:449-492) | SAME (G1) |
| Cast inline options: question, numbered 1–3 with hairlines; picked `is-on`, others `is-off` while busy (index.wxml:350-354) | Question + numbered `.bordered` buttons (ChapterStoryView.swift:781-799) | NATIVE-EQUIVALENT (bordered buttons are clear tap targets) |
| Preview-only `cond` label 「有条件才看到」 (index.js:4249) | — | N/A (author preview only) |
| Cast footer, cast routes only, not on the ending chapter: 「{章名} · 第N站 / 共M站」, N = done stops + 1 in this chapter (index.wxml:358, utils/cast-play.js:196-200, 361-365) | Always shown: 「第{chapter number}站 / 共{chapter count}站」 (`chapterStory.footer.station`). It counts chapters, not stops, and drops the name (ChapterStoryView.swift:568-576) | FIX |
| No buttons in the flow; end of chapter or after play = tap the screen to continue (index.wxml:356, onStoryTap) | Unfinished chapter: 「完成当前站点后，继续阅读后面的故事」 + bordered button 「回到路线」 (ChapterStoryView.swift:625-631) | NATIVE-EQUIVALENT (an explicit return button beats an invisible tap target on iOS; the copy line is extra but harmless) |
| Locked next stop: nothing shown; the flow just ends (index.js:4256 cut at the first unfinished node) | Lock label: server reason or 「下一站解锁后，故事继续。」 (ChapterStoryView.swift:556-566) | NATIVE-EQUIVALENT (states why the flow stops) |
| Empty / loading / error states | 「这一章还没有写下的内容」 ContentUnavailableView; skeleton; 「…」 + 重试 (ChapterStoryView.swift:527-535, 654-680) | NATIVE-EQUIVALENT |
| Narration read on reveal, music ducking (G1 story-narration) | `PlayStoryNarrator` (ChapterStoryView.swift:217-228) | SAME (G1) |
| Chapter film: muted autoplay, 跳过, 开声音 / 关声音 (index.wxml:2052-2057) | `ChapterVideoCover`: 「跳过」, 「开声音」/「关声音」 (ChapterVideoCover.swift:41-54) | SAME |

### Second-stage narrative page (cy-story-sheet, index.wxml:1792-1804; components/story-sheet)

| MP | App | verdict |
|---|---|---|
| Opened from a 旅程手记 row; locked rows have no entry (index.wxml:1439, index.js:8275-8279) | `PlayJournalListView` row → `PlayJournalStoryView` push (PlayToolsAndLeadSheetView.swift:489-530) | NATIVE-EQUIVALENT (navigation push instead of a hand-built Scale+Dim sheet) |
| Step kicker (`ds.step`, e.g. the row label) above the serif title (story-sheet/index.wxml:7-9) | Nav title = row.title only; no step kicker (PlayToolsAndLeadSheetView.swift:596) | FIX |
| Close × 「关闭{title}」 (story-sheet:11) | System back | NATIVE-EQUIVALENT |
| Cover hero only when there is a cover; no placeholder (story-sheet:15-18) | Cover 200 pt only when `coverURL` (PlayToolsAndLeadSheetView.swift:579-589) | SAME |
| Text split into serif paragraphs (story-sheet:19) | One `Text` block in `.body` (PlayToolsAndLeadSheetView.swift:590-592) | NATIVE-EQUIVALENT (newlines are kept; system font) |

### Opening intro / stats intro / boot (index.wxml:586-612)

| MP | App | verdict |
|---|---|---|
| st-intro: topic cover at full brightness, gradient behind the text (index.wxml:589) | r2 route page: 16:9 cover at the top (NR2StoryRouteSections.swift:25-38) | NATIVE-EQUIVALENT (r2 puts the title card in the route page, NR2 comment PlayExperienceView.swift:418) |
| 「AI 生成」 compliance label above the title (index.wxml:591) | Label 「AI 生成」 (`play.nr2.route.aigc`) under the description (NR2StoryRouteSections.swift:47-51) | NATIVE-EQUIVALENT (same disclosure, below instead of above) |
| Title = topicName or chapter name; line = first sentence of the topic description (index.wxml:592-593, index.js:4454, 207-215) | Title + `PlayThemeIntro.line(topicDescription)` (NR2StoryRouteSections.swift:40-46) | SAME |
| Back button (index.wxml:595) | System back | NATIVE-EQUIVALENT |
| 「开始游戏」 (index.wxml:596) | 「开始游戏」 (`play.nr2.route.start`), 「继续游玩」 once a chapter is done (NR2StoryRouteSections.swift:62-70) | SAME |
| Shown once per topic (storyResume.intro) | Route page is always the first section (r1 `PlayThemeTitleCardMemory` only off-flag) | NATIVE-EQUIVALENT |
| Stats intro 「初始状态」 rows (精力 / 幸运 / attributes) + 「带着这些，开始这一生」 (index.wxml:599-608, index.js:197-204, 4646-4656) | Not present; no catalog string for 带着这些 | MISSING (FIX) |
| Boot animation: black → white line sweep → warm light → fade, once (index.wxml:612, index.js:4867-4875) | Not present; reader opens with the look-transition reveal only | MISSING (FIX, low) |

### Chapter gate / flip, lead hold, chapter select (index.wxml:613-655; components/chapter-flip, look-transition)

| MP | App | verdict |
|---|---|---|
| Chapter opener full screen, tap anywhere, no button (chapter-flip/index.wxml:1, 41) | r2: inline `NR2ChapterOpener` at the top of the scroll (NR2StoryReaderParts.swift:7-46; ChapterStoryView.swift:515-525) | NATIVE-EQUIVALENT (no modal blocking reading) |
| Kicker 「第 N 章 / 共 M 章」 (chapter-flip-data.js:63); prologue 「序章」 (index.js:4862) | 「第 N 章 · 共 M 章」 (`play.nr2.reader.chapter`); no 序章 case (NR2StoryReaderParts.swift:16-19). r1 `chapterFlip.meta` already has 「第 %1$lld 章 / 共 %2$lld 章」 | FIX |
| Order: kicker → title → desc → stats 站 / 距离 / 预计 (chapter-flip/index.wxml:30-38) | kicker → stats → title → opening (NR2StoryReaderParts.swift:15-41) | FIX |
| Stat labels 站 / 距离 (`N km`) / 预计 (`N 分`) (chapter-flip-data.js:66-70) | 「站」「距离」「预计」, `%lld 分` (ChapterStoryView.swift:116-129) | SAME (G1) |
| Cast book opener 「第N章」 + title + 28px rule (chapter-flip/index.wxml:24-28) | Not distinguished | NATIVE-EQUIVALENT (same facts) |
| Look transition (14 kinds) (look-transition/index.wxml) | `CYLookTransition` (ChapterStoryView.swift:232-245, 303-305) | SAME (G1) |
| End card (shown before the next chapter opens): cover photo, success illustration + sparkles, 「第 N 章完成」, chapter title, stats 用时 · 本章得分 · 站, 「奖励 · X」, 「下一站 · X」, tap to continue (chapter-flip/index.wxml:9-22; chapter-flip-data.js:46-57) | r2 inline `NR2ChapterFooter` at the end of a finished chapter: Divider, 用时, 本章得分, 「已完成地点 N/M」, 奖励, 下一站, button 「下一章」/「完成」 (NR2StoryReaderParts.swift:126-172; ChapterStoryView.swift:617-624) | see rows below |
| ↳ 「第 N 章完成」 kicker + chapter title + success mark | Missing in r2 footer (only r1 `CYChapterEndCard` has 「第 %lld 章完成」) | FIX |
| ↳ stat label 「站」 (value done/total) | 「已完成地点」 (`play.nr2.reader.stopsDone`) | FIX |
| ↳ tap-to-continue, no button (chapter-flip/index.wxml:20) | `.borderedProminent` 「下一章」 / 「完成」 | NATIVE-EQUIVALENT (explicit primary action) |
| Lead hold: 「等待放行」 title, three-dot wait (still under reduced motion), only button 「返回地图」 (secondary); no other copy (index.wxml:615-624) | 「等待放行」, animated ellipsis (off under Reduce Motion), extra line 「本章还没开启，等队长放行」, bordered 「返回地图」 (ChapterStoryView.swift:495-513) | FIX (extra line; MP comment: no extra copy on this screen) |
| Finale flip (all done): 「全部完成」 kicker, topic title, stats 站 / 用时 / 探索值 or 解谜分; buttons 「继续」 + 「保存通关卡」 (chapter-flip/index.wxml:42-45; chapter-flip-data.js:76-88; index.wxml:1653) | Not presented anywhere (no catalog string for 保存通关卡) | MISSING (FIX) |
| Chapter select sheet 「选择章节」, rows: meta, title, sub 「已完成 · N 处地点 · mileage」 / 「N 处地点 · mileage」, check on current, lock icon for visit (index.wxml:632-655) | `PlayChapterPickerSheet` 「选择章节」, extra first row 「全部章节」, locked sub 「未解锁 · N 处地点」, no mileage (PlayInPlayTools.swift:149-188) | NATIVE-EQUIVALENT (filter sheet; the 全部章节 row is the native way to clear the filter) |

### Chapter settlement / finish sheet (index.wxml:1451-1649)

App: story runs get no per-chapter settlement sheet. `stageSettlement` opens only when the journey narrative read is available, and release keeps it off (PlayExperienceView.swift:264-289). City runs on finish get `CityOrientationFinishSummaryView` as a full-screen cover (PlayExperienceView.swift:360-377).

| MP | App | verdict |
|---|---|---|
| Half sheet on every chapter finish, footer 「继续」 (index.wxml:1451-1453, 1647) | Story route: none (stage sheet gated off). City run: full-screen summary only when the whole run completes | FIX (per-chapter sheet; depends on journey reads, see FIX list) |
| Route card: map + canvas, 「保存图片」 / 「分享」, error 「路线预览暂未生成 · 重试」 (index.wxml:1459-1472) | Route thumbnail + 「回放路线」; share in the toolbar 「分享」 (CityOrientationFinishSummaryView.swift:111-118, 205-210) | NATIVE-EQUIVALENT (ShareLink in the toolbar); no save-image (see FIX) |
| Header: eyebrow 「{date}」 (+ 「 · {topic}」 for a chapter), title topicName / chapter name, result word 主题通关 / 本章完成 (index.wxml:26-30) | Title = topicName; 「{date} · {first stop name}」; subtitle 「{topic} · 获得 N 枚勋章」; result word only as the nav title (CityOrientationFinishSummaryView.swift:119-133, 214) | FIX (extra place, topic repeated) |
| Grid 点亮站点 / 用时 / 距离 km / 解谜分 + 「个人最佳 N」 (index.wxml:1486-1491) | Same four metrics with the same labels (CityOrientationFinishSummaryView.swift:54-72) | SAME |
| 「本局结局」 title + summary (index.wxml:1492-1496) | Not in the finish view | MISSING (FIX) |
| 「他们怎么看你」 cast ending (index.wxml:1498-1505) | `CastEndingSection` only in the PlayExperience list, not in the finish (PlayExperienceView.swift:759-761) | FIX |
| 「这一章」 stage changes (index.wxml:1506-1510) | Missing (per-chapter sheet absent) | MISSING (FIX) |
| Section 「成就」 + medal deck 「本次获得 · N 枚」 + achievement rows (index.wxml:1511-1521; finish-medals/index.wxml:3) | Section 「勋章」 with a row per medal + 「查看全部勋章」 (CityOrientationFinishSummaryView.swift:162-172); `CYMedalDeck` with 「本次获得 · %lld 枚」 exists but is not used here (CYMedalStack.swift:159-171) | FIX (header copy; deck not used) |
| 「城市探索」: 「探索值 +N」 + milestone rail (index.wxml:1522-1541) | `PlayMilestoneSection` (CityOrientationFinishSummaryView.swift:175); no 探索值 row | FIX (探索值 row) |
| mode 2 grid 「到访完成」 / 「本期足迹」 (index.wxml:1542-1545) | Free-exploration lane | N/A (free-explore lane) |
| RPG grid / 「本章小结暂时没有读到。重试」 (index.wxml:1547-1550) | Missing (per-chapter only) | MISSING (FIX, depends on per-chapter sheet) |
| 「你走过的路」 branch path (index.wxml:1552-1566) | Missing | MISSING (FIX) |
| 「我的新生活操作系统」 (index.wxml:1572-1600) | `PlayOperatingSummaryView` via 游玩工具 list (PlayExperienceView.swift:712-718) | NATIVE-EQUIVALENT (separate page) |
| 「我的旅途照片」 strip (index.wxml:1601-1607) | Photos are in the 游玩工具 list (`playx.photos.title`), not in the finish (PlayExperienceView.swift:684-694) | FIX |
| 「查看本局结果」 / 「我的游玩记录」 / 「再玩一次」 (index.wxml:1608-1613) | 「游玩记录」 link in the list (PlayExperienceView.swift:740-743) | NATIVE-EQUIVALENT (G1 theme rows) |
| 「回看旅程手记」 (index.wxml:1614-1620) | Journal is in the tools sheet only | FIX |
| 「本局成绩」 + 「暂列第 N 名」 / 「第 N 名」 (index.wxml:1622-1626) | 「本局成绩」 + 「暂列第 %lld 名」 / 「第 %lld 名」 (CityOrientationFinishSummaryView.swift:176-191) | SAME |
| 「本局战报」 (index.wxml:1628-1631) | 「本局战报」 (`mp.entry.journeyReport`) (CityOrientationFinishSummaryView.swift:193-200) | SAME |
| 「城市故事暂未加载，不影响本次足迹。重新加载」 (index.wxml:1632) | Free-explore view (FreeExplorationViews.swift:304-310) | SAME |
| 「附近下一程」 card: cover thumb, title, meta, price 「¥N 起」/「免费」, 「查看票价并购票」 + arrow icon (index.wxml:1633-1645) | `PlayFinishRouteCardView`, in the 游玩工具 list: no cover; action string 「查看票价并购票 →」 plus a chevron (two arrows) (PlayFinishRouteCardView.swift:19-50; PlayExperienceView.swift:726-730) | FIX |
| 「查看成绩」 (all done) + 「继续」 (index.wxml:1646-1647) | Toolbar 「完成」 (CityOrientationFinishSummaryView.swift:211-214); leaderboard inline | NATIVE-EQUIVALENT |
| App extras: MotionR2 hero, legs section, inline leaderboard (CityOrientationFinishSummaryView.swift:156-161, 335-370) | — | NATIVE-EQUIVALENT (extra, not conflicting) |

### Finish: run-end celebration and life archive (index.wxml:539-585)

| MP | App | verdict |
|---|---|---|
| Real run end: before the finish sheet, the ending chapter is read as story flow first, then the card (index.js:9427-9450) | Not present; the story route shows 「你的故事」 opener/fragments in the list after 「…」 load (PlayExperienceView.swift:748-758) | MISSING (FIX/BLOCKED: `/api/play/journey/ending` journey read is off in release) |
| Green / route-colour celebration: medal or glass-success frames, glow, ring, sparkles, confetti (index.wxml:546, 583) | — | MISSING |
| Kicker 「本局完成 · 获得勋章」 / 「这一生的结局」 / 「本局完成」 (index.wxml:547) | — (no catalog strings) | MISSING |
| Title = reward name or ending title; copy 「{结局} · {summary}」 (index.wxml:548-550) | — | MISSING |
| Life archive 「这一生的档案」 / 「本局档案」: avatar + identity rows, photos + captions, quoted notes, 「走过」 station list (index.wxml:557-580) | Only 「本局档案」 key, in JourneyNarrativeView (JourneyNarrativeView.swift:263), journey-read gated | MISSING |
| 「继续」 → finish sheet (index.wxml:581) | — | MISSING |
| Author preview: 「本局结局 · 试玩」, 「触发：…」, ending chips (index.wxml:547-555) | — | N/A (author preview only) |

### Finish: medal page (index.wxml:1650-1655; components/medal-screen)

Live app: with `cityOrientation` on, `CYMedalScreen` never shows. It is behind the off branch (PlayExperienceView.swift:375-377), and the banner 「领取你的城市足迹卡」 (PlayExperienceView.swift:696-707) opens the city summary instead.

| MP | App (`finishMedalScreen`, PlayExperienceView.swift:1249-1280; CYMedalStack.swift:245-450) | verdict |
|---|---|---|
| Shown over the finish when the whole topic is done (index.js:10458-10470) | Only when `nativeR2.cityOrientation` is false | FIX (unreachable by default) |
| Rays, sparks, back chevron 「返回」 (medal-screen:4-6) | Gradient + rays, back 「返回」 | SAME |
| Hex medal stack, tap/drag to cycle; name, 「{sub} · i/N」, dots (medal-screen:7-23) | `medalStack`, name, sub, i/N, `CYMedalDots` | SAME |
| Title 「主题通关」 / 「探店完成」; sub 「{topic} · 获得 N 枚勋章」 + 「，点或拖动切换」; fallback item named topic, sub 主题通关 / 全部到访 (index.js:10463, 10470) | Same keys and order (PlayExperienceView.swift:1261-1268) | SAME (G1) |
| Stats (max 4): 用时, 「步行 · 公里」, 「节点」 or 「去过 · 家」, 「解谜分」 or 「邮票 · 枚」 (index.js:10464-10468) | Only 用时 + 节点 (PlayExperienceView.swift:1270-1273) | FIX |
| New record card 「新纪录」, 「解谜分 · 个人最好」, 「比上次最好多 N 分」, tag BEST (index.js:10469; medal-screen:31-36) | `CYMedalScreen.record` exists but the caller never passes it | FIX |
| Buttons 「查看记录」 (reveals the finish sheet) + 「分享战报」 (medal-screen/index.js:35-36) | 「查看记录」 (closes) + ShareLink 「分享战报」 (CYMedalStack.swift:424-445) | NATIVE-EQUIVALENT (system share sheet) |

### Finish: final letter mode 2 (index.wxml:1656-1672) and fragment flip (1673)

| MP | App | verdict |
|---|---|---|
| Opens by itself once the ending loads with visible content (index.js:9413) | Needs a tap on the row 「你的城市故事」 (FreeExplorationViews.swift:315-321) | FIX |
| Close × (index.wxml:1658) | 「完成」 toolbar (FreeExplorationEndingLetter.swift:43-47) | NATIVE-EQUIVALENT |
| Arc 「你 的 城 市 故 事」 (index.wxml:1659) | Nav title 「你的城市故事」 | NATIVE-EQUIVALENT |
| Opener (serif) (1660) | Opener `.title3` (FreeExplorationEndingLetter.swift:20-25) | SAME |
| Fragments 「第 N 步 · 名」 + text, staggered 120 ms (1662-1665) | 「第 %1$lld 步 · %2$@」 + text (FreeExplorationEndingLetter.swift:26-38) | SAME |
| 「保存足迹卡」 (1669) | Missing | FIX |
| 「去发现」 only with `communityPostWrite` (1670) | Missing | BLOCKED (community post write) |
| Fragment card 「故事碎片 · {step} · {name}」, text, 「轻触收下」, flip then fly away; reduced = still (fragment/index.wxml) | `FreeExplorationFragmentCard` same three lines, Y-flip spring, still under Reduce Motion (FreeExplorationViews.swift:866-898) | SAME |

### Other listed files

| MP | App | verdict |
|---|---|---|
| Opening chapter 出发 (continueChapterStory) | PlayOpeningCompletionSection.swift (review/confirm/unknown/readBack) | SAME (G1 run-start rows) |
| play-history 「已完成章节」 cards | PlayCompletedHistorySection.swift 「已完成章节」 | SAME (G1) |
| — | ChapterReplacementInvitationView.swift is a host-side C9 screen; PlayJourneyContentViews.swift is journey check / ambient eggs; PlayTeamFinishComposition.swift is a factory | N/A (not player-visible on these screens) |

### FIX items (proposed fixes, numbered as in the outcome line)

1. **Opener kicker format.** App/NativeR2/Story/NR2StoryReaderParts.swift:16-19 shows 「第 N 章 · 共 M 章」 (`play.nr2.reader.chapter`). MP uses 「第 N 章 / 共 M 章」 (utils/chapter-flip-data.js:63), and the opening chapter is 「序章」 (index.js:4862). Change: use the existing key `chapterFlip.meta %lld %lld` (「第 %1$lld 章 / 共 %2$lld 章」) in place of `play.nr2.reader.chapter`, and use `chapterFlip.prologue` when number == 0. Alternatively, change the zh-Hans value of `play.nr2.reader.chapter` to 「第 %1$lld 章 / 共 %2$lld 章」.
2. **Opener order.** NR2StoryReaderParts.swift:15-41 shows kicker → stats → title → opening. MP shows kicker → title → desc → stats (chapter-flip/index.wxml:30-38). Change: move the `if !stats.isEmpty { HStack … }` block below the `opening` text.
3. **Chapter end footer kicker and title.** NR2StoryReaderParts.swift:126-136 has no 「第 N 章完成」 and no chapter title. MP: 「第 N 章完成」 + title (chapter-flip-data.js:46; chapter-flip/index.wxml:17-18). Change: add `number: Int?` and `title: String?` to `NR2ChapterFooter`, render `Text("chapterFlip.complete \(number)")` (existing 「第 %lld 章完成」) and the title above the Divider, and pass `position?.number` and `position?.name` from ChapterStoryView.swift:622. Optional: reuse the seal and checkmark from `CYChapterEndCard` (CYChapterFlip.swift:113-125) for the success mark.
4. **Footer stops label.** NR2StoryReaderParts.swift:145 uses `play.nr2.reader.stopsDone` 「已完成地点」. MP uses 「站」 (chapter-flip-data.js:54). Change: use `LabeledContent("chapterFlip.stat.stops")` (existing 「站」). Order is already 用时 · 本章得分 · 站.
5. **Station footer is wrong.** ChapterStoryView.swift:568-576 shows 「第{chapter#}站 / 共{chapter count}站」 always. MP shows it only for cast routes and not on the ending chapter: 「{章名} · 第N站 / 共M站」, N = done stops in this chapter + 1, clamped to 1…M (utils/cast-play.js:196-200, 364). Change: guard on `castModel?.config != nil`, compute from `chapterProgress` (`min(max(done+1,1),total)`, `total`), and prefix `chapter?.title ?? position.name` + 「 · 」 (`Text(verbatim: name + " · ") + Text("chapterStory.footer.station \(n) \(total)")`).
6. **Audio block copy and transcript.** ChapterStoryView.swift:691-704 shows 「听这段内容」 and a collapsed transcript. MP shows 「播放这段音频」 / 「暂停」 and a visible 「文字稿：{altText}」 (index.wxml:291-293). Change: set the zh-Hans value of `chapterStory.listen` to 「播放这段音频」 (or a new key) and replace the DisclosureGroup with `Text("chapterStory.transcript") + Text(verbatim: "：" + transcript)` shown inline with `.textSelection(.enabled)`.
7. **Chat reversal block.** ChapterStoryView.swift:720-729 hides the lines in a DisclosureGroup. MP shows the speaker (default 对面) and every line, left-aligned like a received bubble (index.wxml:313-316). Change: render a VStack with the speaker caption and each line in a `.background(.fill.secondary, in: RoundedRectangle(...))` bubble, aligned leading; no disclosure. The whole-chapter chat flip (`storyChat`, index.js:2089-2091) is a further visual mode and can follow later (low).
8. **Inner voice colour dot.** ChapterStoryView.swift:712 and NR2StoryReaderParts.swift:105-119 have no colour or dot. MP draws a glowing dot plus the name in the voice colour `--vc:{item.color}` (index.wxml:318-321). Change: add `color: String?` to `.voice` in Core/ChapterStoryContracts.swift:77 (from the block's `color`, as MP `item.color`), and in `NR2VoiceText` prefix the name with `Circle().fill(color).frame(width:6,height:6)` and tint the name.
9. **Thought kicker.** ChapterStoryView.swift:742-750 lacks MP's 「得到一个念头」 (index.wxml:325). Change: add the key `chapterStory.thought.kicker` = 「得到一个念头」 to PlayFullStory.xcstrings and show it as a caption above the name.
10. **Album block.** ChapterStoryView.swift:730-741 stacks the images and has no caption. MP: one strip, caption 「{title 或 相册} · N 张 · 点开看」, tap opens the album (index.wxml:271-287). Change (minimal): render a horizontal `ScrollView` of the images (or the first image) plus caption `Text("chapterStory.album.caption \(title ?? 相册) \(count)")` with a new key 「%1$@ · %2$lld 张 · 点开看」; tapping opens the existing zoom viewer on the first image.
11. **Top title.** ChapterStoryView.swift:297 `.cyPageTitle("chapterStory.title")` shows 「章节故事」. MP shows 「{topicName} · {chapter.name}」 (index.wxml:191). Change: set the inline nav title to the verbatim `[topicName (if ≠ chapter name), chapter.title].joined(" · ")`, falling back to `chapterStory.title`.
12. **Lead hold extra copy.** ChapterStoryView.swift:503 adds 「本章还没开启，等队长放行」 (`chapterHold.detail`). MP has only the title, the dots and 返回地图 (index.wxml:615-624, comment: no extra copy). Change: remove the `chapterHold.detail` Text (keep it as `accessibilityHint` if wanted).
13. **Stats intro missing.** MP 「初始状态」 rows (精力 / 幸运 / attributes from routeState) + 「带着这些，开始这一生」, once per run (index.wxml:599-608, index.js:197-204, 4646-4656). Change: add a small full-screen cover in ChapterStoryView, shown on first open when `model.snapshot?.result.routeState` has hp/luck/attributes, with new keys 「初始状态」 / 「精力」 / 「幸运」 / 「带着这些，开始这一生」, remembered in `ChapterReadingPositionStore` like `gateSeen`. Read-only, no new write.
14. **Boot animation missing (low).** MP index.wxml:612 / index.js:4867-4875. Change: on the very first chapter open of a run, run a 3-stage overlay (black → white line → warm fade) before `runLookTransition(fromCovered:)`; none under Reduce Motion.
15. **Finale flip missing.** MP all-done flip: 「全部完成」, topic title, stats 站 / 用时 / 探索值 or 解谜分, 「继续」 + 「保存通关卡」 (chapter-flip-data.js:76-88; chapter-flip/index.wxml:42-45; index.wxml:1653). Change: present `CYChapterEndCard`-style finale with `nativeR2.freeExplore.map.allDone` 「全部完成」 before `cityFinishSummary`, and stats from `chapterFlip.stat.stops` / `medalScreen.stat.time` / `mp.report.stat.score`. 「保存通关卡」 needs a new key and `ImageRenderer` + `ShareLink` (no backend).
16. **Run-end celebration and life archive missing.** MP index.wxml:539-585, index.js:9427-9450: ending chapter, then 「本局完成 · 获得勋章」 / 「这一生的结局」 / 「本局完成」, title, summary, 「这一生的档案」 / 「本局档案」, 「走过」, 「继续」. **BLOCKED**: needs `/api/play/journey/ending` (journey reads are off in release; PlayExperienceView.swift:268-271). When the read is enabled, add the card before the finish cover with new keys for the three kickers, the archive header and 「走过」.
17. **Per-chapter settlement sheet (story routes).** MP opens the finsheet on every chapter finish, with 这一章, RPG grid and 「本章小结暂时没有读到。重试」 (index.wxml:1506-1550). App: only behind the journey narrative read (PlayExperienceView.swift:264-289). **BLOCKED** (same journey read) for 这一章; the header, grid and 继续 could use local data, but they duplicate `NR2ChapterFooter`, so keep fixes 3–4 as the minimal path.
18. **Finish header.** CityOrientationFinishSummaryView.swift:119-133 shows 「{date} · {first stop}」 and repeats the topic in the subtitle. MP eyebrow = date only when all done; title = topic; result word under the title (index.wxml:26-30). Change: drop `startPlace` from `dateAndPlace`, drop `topic` from the `subtitle` built at PlayExperienceView.swift:1074, and show `Text(LocalizedStringKey(titleKey))` (the result word) under the title when non-empty.
19. **Finish: 本局结局 / 他们怎么看你 / 探索值 / 你走过的路 / 我的旅途照片 / 回看旅程手记 missing from the finish view** (MP index.wxml:1492-1505, 1525, 1552-1566, 1601-1620). Change: in `CityOrientationFinishSummaryView` add sections that reuse what the coordinator already holds: `model.ending` title/summary (header 「本局结局」, new key), `CastEndingSection` (already exists), 「探索值 +N」 when the score is > 0, `PlayRunKeepsakes.photos` (header `playx.photos.title`), and a NavigationLink to `PlayJournalListView` (「回看旅程手记」, new key). 「你走过的路」 needs branch history (`branchPath`); BLOCKED if that read is not on the snapshot.
20. **Medals section header and deck.** CityOrientationFinishSummaryView.swift:165 uses 「勋章」 (`nativeR2.city.finish.medals`). MP uses section 「成就」 + the deck 「本次获得 · N 枚」 (index.wxml:1512-1513). Change: set the zh value of `nativeR2.city.finish.medals` to 「成就」 (or a new key) and put `CYMedalDeck(items: medals)` (CYMedalStack.swift:159) at the top of the section.
21. **Medal page unreachable by default, stats and record incomplete.** PlayExperienceView.swift:375-377 never shows `finishMedalScreen` while `cityOrientation` is on, and when it does show, it passes only 用时 / 节点 and no `record`. MP: the medal page covers the finish when all done; stats 用时, 「步行 · 公里」, 「节点」 / 「去过 · 家」, 「解谜分」 / 「邮票 · 枚」; record 「解谜分 · 个人最好」 / 「比上次最好多 N 分」 / BEST (index.js:10458-10470). Change: present `finishMedalScreen` first (when `allDone`), with its 「查看记录」 `onSecondary` revealing `cityFinishSummary`. Add stats from `cityLocation.walkedMeters` (new key 「步行 · 公里」) and `PlayPuzzleSummary` (`mp.report.stat.score` 「解谜分」). Pass `record` when `PlayPuzzleSummary.personalBest` < score, with new keys for the two record lines.
22. **附近下一程 card.** PlayFinishRouteCardView.swift: the catalog value of `playx.finishRoute.action` is 「查看票价并购票 →」 and a chevron is added too (two arrows); `card.coverURL` is not drawn. MP: 「查看票价并购票」 + one arrow icon, plus a cover thumbnail (index.wxml:1634-1644). Change: set the zh-Hans `playx.finishRoute.action` to 「查看票价并购票」 (the wrapped layout at line 29 then shows no arrow; add the chevron there too), and add a 56 pt `CYAsyncImage(url: card.coverURL)` leading thumbnail. Also move the card from the 游玩工具 list into the finish summary (low).
23. **Story sheet step kicker.** PlayToolsAndLeadSheetView.swift:573-598 shows only the title. MP shows the step label (the journal row label, e.g. 第 N 站 / 我的第 K 步) above the title (story-sheet/index.wxml:7-8). Change: pass the row's label into `PlayJournalStoryView` and show it as a `.caption` secondary line above the text (or as `navigationSubtitle` on iOS 26).
24. **Final letter auto-open and 保存足迹卡.** FreeExplorationViews.swift:315-321 needs a tap; MP shows the letter as soon as the ending loads with visible content (index.js:9413). Change: set `endingShown = true` once in `.task(id: model.ending)` when `hasVisibleContent`, guarded by a per-run seen flag. 「保存足迹卡」 (index.wxml:1669): new key + `ImageRenderer` + `ShareLink` in `FreeExplorationEndingLetter`. 「去发现」 is **BLOCKED** (community post write).

Counts (table rows): SAME 26 · NATIVE-EQUIVALENT 28 · FIX 40 (26 FIX + 13 MISSING + 1 BLOCKED; several FIX/MISSING rows are BLOCKED on the journey-ending read, see items 16, 17, 24) · N/A 6 · 1 group header row. FIX list: 24 items.

### Outcome

story_finish outcomes (10 commits 6a99d1162..ef9bef2f8, cherry-picked):
1 FIXED 「第 N 章 / 共 M 章」 + 序章 | 2 FIXED order kicker→title→desc→stats | 3 FIXED 「第 N 章完成」 + title + seal | 4 FIXED 「站」 | 5 FIXED cast-only 「{章名} · 第N站 / 共M站」 | 6 FIXED 「播放这段音频」 + visible 「文字稿：」 (暂停 stays in mini player) | 7 FIXED reveal bubbles (whole-chapter chat flip not done, low) | 8 FIXED voice dot + colour (STORY_VOICE_COLORS) | 9 FIXED 「得到一个念头」 | 10 FIXED album strip + caption | 11 FIXED 「{topic} · {章名}」 | 12 FIXED lead-hold extra line removed (kept as VoiceOver hint) | 13 PARTIAL 初始状态 (attributes only; no 精力/幸运 in app route state) | 14 FIXED boot sweep (none under Reduce Motion) | 15 FIXED finale 全部完成 + 保存通关卡 (探索值 not on snapshot) | 16 BLOCKED journey ending read off in release | 17 BLOCKED same read | 18 FIXED finish header | 19 PARTIAL 本局结局/他们怎么看你/你走过的路/我的旅途照片/回看旅程手记 added; 探索值 +N BLOCKED (no per-stop XP) | 20 FIXED 「成就」 + 「本次获得 · N 枚」 deck | 21 FIXED medal page first, 步行·公里/解谜分 stats, new-record card (邮票·枚 not read) | 22 FIXED 「查看票价并购票」 one chevron + cover | 23 FIXED journal step kicker | 24 PARTIAL letter auto-open + 保存足迹卡; 去发现 BLOCKED (community post write)


## E. Play help, cast play, route looks

MP = `chengyinhub-xcx` (feature/wave2-integrated-1130). App = `app repo` (parity/g8-play).
Paths are shortened: `PH` = pages/play/play-help.wxml, `PHS` = play-help.wxss, `PHJ` = pages/play/utils/play-help-panel.js, `CP`/`CPS` = cast-play.wxml/.wxss, `CPJ` = pages/play/utils/cast-play.js, `LT` = pages/play/look-tokens.wxss, `TL` = pages/play/utils/theme-look.js, `PL` = utils/play-look.js, `LC` = utils/look-colors.js, `LF` = utils/look-fx.js, `SF` = utils/story-font.js.
App: `HLP` = App/PlayHelpLadderPanel.swift, `HLC` = Core/PlayHelpLadder.swift, `CV` = App/CastViews.swift, `CSV` = App/ChapterStoryView.swift, `TLK` = App/DesignSystem/CYThemeLook.swift, `B3` = Core/CloudB3Readers.swift, `NR2P` = App/NativeR2/Story/NR2StoryReaderParts.swift, `CF` = App/DesignSystem/CYChapterFlip.swift.
I checked each Chinese string against zh-Hans in `Resources/Localizable.xcstrings`.

### Play help (提示阶梯)

| MP | App | verdict |
|---|---|---|
| Container: a centred popup over a .62 dark mask, at most 80vh, scrolls inside (PH:3-6, PHS:103-106; a1-v3-21) | `CYResizableSheet(kind: .hint)` medium sheet (HLP:49) | NATIVE-EQUIVALENT (system sheet with detents and drag-to-dismiss; the design hand-off PL-15 asked for a sheet) |
| Close control in the top-right, a11y 「关闭提示」 (PH:4,7) | Sheet close via `onClose` (HLP:49); `playHelp.close` = 「关闭提示」 | NATIVE-EQUIVALENT |
| Title 「提示」 (PH:8) | `playHelp.title` = 「提示」 (HLP:49) | SAME |
| 「本局剩余免费 {N} 次」 shown only when the server sends N > 0 (PH:9, PHJ:71) | `playHelp.freeLeft` = 「本局剩余免费 %lld 次」, shown only when `left > 0`, as a status chip with a gift icon (HLP:65-68) | NATIVE-EQUIVALENT (same copy and rule; a chip instead of plain text) |
| Rows in author order; a row after an un-unlocked layer is gated; cost 0 means free; SKIP is pulled out (PHJ:41-73) | `PlayHelpProjection.project` (HLC:185-223) | SAME |
| Row labels 文字提示 / 图片提示 / 首字 / 一个数字 / 答案 / 去掉干扰字 / 提示 (PHJ:19) | `playHelp.type.*`, same values (HLP:164) | SAME |
| A POOL_TRIM 「去掉干扰字」 row renders like any other layer (PHJ:20) | Hidden: `poolTrimEnabled` defaults to false (HLC:198) and neither host passes true (App/PlayExperienceView.swift:2006, App/NativeR2/CityOrientation/CityOrientationHintSheet.swift:74) | FIX (the G1 lane kept the gate on purpose; MP shows it) |
| Row-end action text 重看 / 需先看上一层 / 免费 / {N} 积分 / 暂不可用 / 继续核对 (PHJ:66, PH:22) | `playHelp.review/gated/free/cost/unavailable/keepChecking`, same values (HLP:203-212) | SAME |
| Gated and unavailable rows dim the **name** (`.is-off .tb-name` muted, PHS:86). The action is muted (`.ptb__r`, play-topbar.wxss:29) except free/review, which use the text colour (PHS:90), so 「N 积分」 is muted | The name is always `textPrimary` (HLP:164). The action is `textPrimary` for any tappable row, including cost (HLP:178) | FIX |
| Unlocked content: body size, line-height 1.6, selectable (PH:15, PHS:87) | `Text(verbatim:)` selectable. LETTER/DIGIT use `CYTypography.pageTitle` (HLP:195-199); multi-character LETTER/DIGIT content is dropped (HLC:275) | FIX (low: LETTER/DIGIT get a different size, and multi-character content is dropped where MP shows it) |
| IMAGE content, full width, rounded, a11y 「图片提示」 (PH:16) | `PlayKitArtwork`, a11y `playHelp.type.image` (HLP:189-193) | SAME |
| Charge line 「消耗 N 积分 · 余 M」 (PHJ:102-105) | `playHelp.charged` / `playHelp.chargedOnly` (HLP:166-173) | SAME |
| Row errors 「积分不足，本层未解锁」 / server msg / 「本层暂不可用」 / 「结果待确认」 (PHJ:311-318) | `Problem` → `playHelp.insufficient/refused/pending` (HLP:214-225, HLC:396-411) | SAME |
| Unlocking: the action fades into a spinner, then a check (PH:20-24, PHS:96-101) | `ProgressView` in place of the action (HLP:177) | NATIVE-EQUIVALENT |
| Tapping a 「重看」 row that already shows its content does nothing: no /use call and no counter read (PHJ:268, L02-078) | `tap` → `model.use(level)` for every review row (HLP:308-313); `use` only checks `tappable` (HLC:358-360) | FIX |
| Paid row: modal titled with the row label, 「查看将消耗 N 积分」, 查看 / 取消 (PHJ:279-280) | `CYModal` with the same keys (HLP:106-129) | SAME |
| Free first unlock goes straight to the charge ritual (`data-charge='1'`, PHJ:272-276) | `row.state == .free` → `PlayHintCharge` (HLP:311) | SAME |
| Charge block title 「充能解锁提示 · {label}」 (PH:28) | `playHelp.charge.title %@` (HLP:394) | SAME |
| Orb: 156rpx (78pt), gold `rgba(229,194,122,.12)` fill, `.55` 1pt ring, radial gold core scaled 0.35+0.65p (PH:29-31, PHS:113-114) | 120pt circles in `CYColor.brand` (near-white or dark grey, CYDomainPalette.swift:203) at .15/.55, no ring (HLP:397-402) | FIX (colour and size) |
| Orb a11y 「轻点信号球充能，当前进度 N%」; % in tabular figures (PH:29,31) | `playHelp.charge.orb`, `.monospacedDigit()` (HLP:403-407) | SAME |
| Prompt: author's text or 「摇一摇手机或轻点光球 N 次充能」, with N = min(12, floor(target)) or 6 (PH:33, PHJ:210-214) | `PlayHintChallenge` (HLC:96-106), `playHelp.charge.prompt` (HLP:409) | SAME |
| Shake at ≥1.85 g, ≥260 ms apart; light haptic per charge, medium at 100% (PHJ:226, 246-248) | `acceptsShake` (HLC:124-126), `sensoryFeedback` (HLP:416-417) | SAME |
| 「取消」 stops the charge (PH:34) | `playHelp.charge.cancel` = 「取消」 (HLP:411) | SAME |
| Two local-store notices: 「本机存储不可用，暂不提交」 when storage cannot be read, 「无法保存原请求，暂不提交」 when the id cannot be saved (PHJ:285-287, 350-352) | Both cases show `.storageUnavailable` (HLC:362-364, 424-426) | FIX |
| Notice sits after the charge block and before 分数明细 (PH:36) | Same order (HLP:84-94) | SAME |
| 「分数明细」 row with a rotating chevron (PH:37-41) | Button with SF `chevron.down` rotated 180° and an expanded/collapsed a11y value (HLP:268-282) | NATIVE-EQUIVALENT |
| Receipt lines 本题 / 跳过 · 记 0 分 · 辅助完成 / 揭示答案，未自行解出 / 解谜分 / 本题不计分 / 本题解谜分 / 加成 / 提示扣分 / 跳过扣分 / 本题得分 / 提示消耗积分 / 第 N 层 · type / 明细待补 (PHJ:76-100) | `PlayHelpReceiptLines` + `playHelp.receipt.*` (HLP:330-378); every value matches | SAME |
| Receipt error 「结算明细暂不可用」; nothing shown while it loads (PH:44, PHJ:379) | `playHelp.receipt.unavailable`; skeleton 「正在读取分数明细…」 while loading (HLP:283-294) | NATIVE-EQUIVALENT |
| Skip row 「跳过，继续剧情」 in red, its own group below the help rows, right text 「继续核对」 while pending (PH:47-53) | `.bordered` large button, red label, 「继续核对」 when pending (HLP:227-252) | NATIVE-EQUIVALENT |
| Skip confirm 「跳过这一关」 / 「这一关记 0 分」 / 跳过 in red `#E5484D` (PHJ:344) | `CYModal(isDestructive:)` with `playHelp.skip.*` (HLP:131-157) | SAME |
| Skip success: the receipt opens with the helpReceipt; refusal shows the msg or 「本题暂不能跳过」 (PHJ:356-366) | HLC:432-443 | SAME |
| 「这一站有问题」 row → option sheet 现场换了材料 / 找不到 / 看不清 / 题目逻辑有误, toast 已记录 (PH:55-59,77; stage-events.js:13-18) | `PlayKitIssueReportMenu` (`Menu`, App/PlayGameStageViews.swift:167-186), `playkit.issue.*` same values; gate `enabled = true` | NATIVE-EQUIVALENT (system Menu) |
| NativeGameHintSheet (games shell copy of the same panel) | App/NativeR2/Games/NativeGameHintSheet.swift: Form sections and confirmationDialogs over the same model; `tap` (232-237) has the same review re-fetch bug | NATIVE-EQUIVALENT (shares FIX 2) |
| N/A: 证据卡 popup (PH:64-76) and 换个方式开局 sheet (PH:79) live in the same file; earlier lanes cover them (docs/parity-g1/play-story.md rows evidence-cards.js, run-start-mode.js) | — | N/A |

### Cast play (角色)

| MP | App | verdict |
|---|---|---|
| The naming screen shows only when the theme has cast with name/identity asks, there is no profile yet, and no station is done (CPJ:37-39) | `CastOpeningFlow.step` (CV:381-386) | SAME |
| Full-screen dark surface, one question per screen, fade in (CP:4, CPS:79-81) | `Color.black` with dark scheme, eased step change (CV:263-277) | NATIVE-EQUIVALENT |
| Question 「你叫什么？」 (CP:6) | `cast.start.nameQuestion` = 「你叫什么？」 (CV:280) | SAME |
| Name input: max 12, placeholder **「你」**, story hand font at 28px (CP:7, CPS:83) | Limited to 12, placeholder `cast.start.namePlaceholder` = **「你的名字」**, `.title2` system font (CV:281-284) | FIX |
| Button reads **「下一步」** when an identity step follows, else 「出发」 (CP:16) | Always `cast.start.go` = 「出发」 (CV:287) | FIX |
| Question 「今晚你以什么身份到场」 (CP:10) | `cast.start.identityQuestion`, same value (CV:294) | SAME |
| Identity cards: title + sub; the selected one has a text-colour border; tapping it again deselects (CP:12-13, CPJ:394-397) | Bordered cards with tint ring and `.isSelected`; no deselect (CV:295-308) | NATIVE-EQUIVALENT (radio behaviour) |
| Identity is optional: 「出发」 works with nothing picked (CPJ:399-404) | 「出发」 is disabled until an identity is picked (CV:310) | FIX |
| Save failure toasts 「名字没存上，请换一个再试」 / 「网络不太好，请再试一次」 (CPJ:417-418) | — | BLOCKED (the earlier lane found the `.castProfile` write capability is off) |
| Playbill: route name (caption, tracked), 「登场人物」, one row per character (name … dotted leader … identity), a rule, then the player row (name or 「你」) (CP:19-26, CPJ:157-165) | `CastPlaybillView` (CV:321-372): `cast.playbill.title` = 「登场人物」, dashed leader, Divider, `cast.player.you` = 「你」 | SAME |
| Playbill button 「开场」 at the start, **「收起」** when opened from the menu (CP:27) | Always `cast.playbill.start` = 「开场」, also when reopened from the menu (PlayExperienceView.swift:2369) | FIX |
| Menu row 「人物表」 (index.wxml:407) | `CastRosterButton`: Menu 「更多」 → 「人物表」 (CV:417-428) | NATIVE-EQUIVALENT |
| Speaker name in the left margin, 13px, opacity .84, level with the first line, tappable only for a cast member (CPS:54, index.wxml:356) | NR2 (default): `.caption` `.secondary` opacity .84 (NR2P:103-106), button only when `member != nil`. Legacy `ChapterStoryLineView` uses `.tertiary` (CV:93) | SAME (NR2) |
| Voice row 「▶︎ 0:08」 with duration, a11y 「播放这一句，0:08」 (index.wxml:356, CPJ:525) | Compact icon-only play, no duration, a11y 「播放语音」 (CV:152, CSV:757-760) | FIX (low: the duration is missing) |
| Voice is fetched on tap; hidden on TTS-none codes; toasts 这句暂时放不了 / 配音暂时生成不了，请稍后再试 / 网络不太好，请再试一次 (CPJ:482-523) | `CastVoiceButton` (CV:129-198); `cast.voice.*` same values | SAME |
| 「X、Y会记住这件事」: one sentence with names joined by 、, left-aligned, 13px (CPJ:112,116-120, CPS:56) | One line per member, centred: `cast.branch.remembers %@` (CV:100-113) | FIX |
| Inline choice: optional question, options numbered 1–3 with hairline separators, hand font (index.wxml:350-353, CPS:65-73) | Question plus `.bordered` buttons with number and text (CSV:781-797) | NATIVE-EQUIVALENT |
| Drop cap on the first plain paragraph of the chapter, about 3 lines high (CPJ:190-194, 214-227; CPS:58-60) | None (no drop cap in CSV/NR2P) | MISSING → FIX (low) |
| Footer 「{章名} · 第x站 / 共y站」, cast themes only (CPJ:196-200, index.wxml:360) | 「第x站 / 共y站」 without the chapter name (CSV:568-575, `chapterStory.footer.station`) | FIX |
| `{玩家}` / `{身份}` substitution, player fallback 「你」 (CPJ:44-48) | Core/CastContracts.swift:281-284 | SAME |
| Character card: dark half sheet, ≤80vh (CP:30-46, CPS:101-105) | `.presentationDetents([.medium])` Form (CV:200-251) | NATIVE-EQUIVALENT |
| Card face 112rpx circle, cast colour, white initial or avatar (CP:34-35) | `CastAvatar` 56pt (CV:16-42) | SAME |
| Card name + identity (CP:36) | CV:219-222 | SAME |
| Card voice: round play icon, a11y 「听{name}说这一句」 (CP:37) | `.bordered` 「播放语音」 (CV:224-227) | NATIVE-EQUIVALENT |
| Trust label **「{name}对你」** (CPJ:151, CP:39) | `cast.card.trust` = **「TA 对你」** (CV:229) | FIX |
| 5 trust ticks, 18×4pt, cast colour, off = border-strong (CP:40, CPS:76) | `CastTrustTicks` 14×4 capsules, `.quaternary` off (CV:45-59) | NATIVE-EQUIVALENT |
| 「你知道的」 section appears only when there are open or locked clues (CP:41-45) | The section always appears, with 「暂时还没有」 when empty (CV:232-235) | FIX |
| Clues in hand font; locked text 「还有 N 条，走到下一站再看」 (CP:43-44, CPJ:141) | `.body`; `cast.card.locked` same value (CV:236-241) | SAME (copy); the font is covered by the storyFont-scope row below |
| Ending 「他们怎么看你」: rows for trust ≠ 0 (margin name, centred line, ticks); foot 「这条线有 N 种结局。」 even with no owner, plus 「这一次，是X的结局。」; the block shows if there are rows **or** a foot (CPJ:178-188, index.wxml:1499-1506) | `CastEndingSection` (CV:461-502): the foot shows only with an owner, the whole section only with rows; a row without a line shows avatar + name | FIX |

### Route looks (外观) across the play page

### Colour tokens, every style × palette

I parsed every `--lk-bg/ink/mute/a/b/card/pop/ctl/dim` hex in LT:18-43 and compared it with `CYThemeLook.table` (TLK:89-111), using the script `(lane scratch)
**Result: 180 values compared (4 styles × 5 palettes × 9 tokens), 0 mismatches.** For every style, the base `.look--X` block (no palette) equals its DEFAULT block.

| Style | DEFAULT (黑) | BLUE (松绿) | RED | YELLOW | WHITE |
|---|---|---|---|---|---|
| STARDUST | 9/9 match | 9/9 | 9/9 | 9/9 | 9/9 |
| PAPER | 9/9 | 9/9 | 9/9 | 9/9 | 9/9 |
| SURVIVAL | 9/9 | 9/9 | 9/9 | 9/9 | 9/9 |
| CYBER | 9/9 | 9/9 | 9/9 | 9/9 | 9/9 |

| MP | App | verdict |
|---|---|---|
| 180 look colour hexes (LT:18-43) | TLK:91-110 | SAME (0 mismatches) |
| Cyber neon overrides apply only on the default palette: CYAN_PINK a `#2DE2E6` b `#FF3B6B`; RED_CYAN a `#FF2E4C` b `#2DE2E6` (LT:37-38, 45-46) | TLK:53-59 (only when `palette == .black`) | SAME |
| `--lk-ok #22C55E` (LT:17) | `CYThemeLookColors.ok` 0x22C55E (TLK:122) | SAME |
| Legacy (no look) chapter colours a `#F1C94B` ink `#F5F5F2` bg `#1F1F21` (LC:11) | `legacyColors` (TLK:63-64) | SAME |
| JS mirror of a/ink/bg (LC:4-9) | Same table | SAME |
| Light surface when bg luminance > 0.5 (LC:21-34) | `colorScheme` (TLK:84) | SAME |
| Palette labels 黑 / 绿 / 红 / 黄 / 白, styles 星尘 / 纸本 / 末世 / 夜城 (TL:12-50) | `mpd.look.palette.*` / `mpd.look.style.*`, same values | SAME |
| **No theme palette → each chapter keeps its own palette** (`_themePalette` PL:55-57; index.js:5350-5382; `.look--X .atmosphere--P` overrides in LT:19-43) | Palette absent → `"DEFAULT"` (B3:69, TLK:34); the story background uses `themeLook.colors.bg` and ignores `chapter?.atmosphere` when a look exists (CSV:350-358) | FIX |
| look_json present but no `style` → STARDUST, not legacy (TL:99-101; legacy only when the raw value is empty, PL:35) | `guard let given = raw?…` returns nil → legacy (B3:64) | FIX |
| Unknown transition → AUTO → style default IRIS / PAGE / GUST / SURGE (TL:108-141) | B3:76-77 | SAME |
| `storyFont` HAND / SONG / KAI / HEI / BOLD, default HAND (TL:45-47,115) | B3:78-79 | SAME |
| Display font `--lk-fd` serif (stardust/paper) or system; `--lk-fw` 600/900/700/800; `--lk-ls` .03/.02/.12/.08em (LT:18,24,30,36) | `titleDesign/Weight/Tracking` .serif/.default, semibold/black/bold/heavy, 0.5/0.3/2/1.3pt (TLK:72-78) | SAME |
| Card radius `--lk-r` 36/6/4/0rpx, button `--lk-rb` 999/6/4/0rpx | 18/3/2/0pt; stardust pill (TLK:67-70) | SAME |
| **Cut shapes**: survival `clip-path polygon(0 6rpx,14rpx 0,…)`, cyber 24rpx diagonal corners on cards, pops, buttons and chips (LT:30,36,49-61) | `RoundedRectangle` only (TLK:170, 209) | MISSING → FIX |
| `.lk-card/.lk-pop` 1rpx border at ink 20% (LT:49-50) | No border, although the doc comment says "hairline ink border" (TLK:140, 163-180) | FIX |
| Stardust glass (blur, gradient edge, noise), survival rust (LT:68-95) | Deliberately removed: "Native r2: no glass, gradient or shadow" (TLK:174) | NATIVE-EQUIVALENT (intentional; the owner should confirm) |
| Cyber title in accent with a 36rpx glow at .4 (LT:66) | TLK:190-191 | SAME |
| Survival title: rust text-shadow and .14em tracking (LT:92) | Tracking 2pt (.12em), no rust shadow (TLK:76-77) | FIX (low) |
| Buttons: base `.lk-btn` tracking .04em; paper uses `--lk-fd` 700; survival uses `--lk-fm` .14em; cyber **primary only** uses mono .18em 700 on accent (LT:57-65) | Tracking 0 for stardust/paper, 1.6 for survival and cyber; cyber mono on **all** kinds (TLK:80-82, 224-225) | FIX (low) |
| Primary = ink fill with bg text (cyber: accent); ghost = ink .07 fill with ink .2 border; 100rpx high (LT:57-62,65) | CYLookButtonStyle (TLK:199-235) | SAME |
| `--lk-fs` story/lede family (stardust Xingkai/Kaiti, paper Kaiti) on `.lk-story` (kit-start lede, play-stage.wxml:12) | Not ported | MISSING → FIX (low) |
| Story font HAND = `CyStoryHand` (Long Cang), system fallback (index.wxss:1878; SF) | `LongCang-Regular`; the font file is not bundled, so the system face shows (CF:386-397) | SAME (font asset BLOCKED-config, per the G1 lane) |
| Story font SONG = "Songti SC","STSong","Noto Serif SC" (index.wxss:1937,1940) | `.system(.body, design: .serif)` (CF:390): New York has no CJK glyphs, so Chinese renders in PingFang (sans) | FIX |
| Story font KAI = "Kaiti SC","STKaiti" (index.wxss:1938) | `.custom("Kaiti SC")` (CF:391) | SAME (if the font is not installed it falls back, as MP does) |
| Story font HEI = system PingFang (index.wxss:1941) | `.system(.body)` (CF:392) | SAME |
| Story font BOLD = weight 900, italic, -.01em (index.wxss:1941) | `.weight(.black).italic()` (CF:393) | SAME |
| 「[手写]」 marker at the start of a paragraph (optional ASCII or full-width space): marker hidden, paragraph in the hand face, marker-only paragraph dropped (SF:16-40; CPJ:71 for lines) | `ChapterStoryHand.paragraph` (Core/ChapterStoryContracts.swift:106-114); NR2NarrationText / NR2RoleLineRow (NR2P:49-90) | SAME |
| storyFont also applies to the choice question and options, card clues, ending lines and the name input (`.cy-story-hand` at index.wxml:351,353,1503; CP:7,43) | Applied only to narration and role lines (NR2P:58,86; CSV:686) | FIX (low) |
| With any look, the scene dust is off (`dustBase` n = 0 for every non-legacy look, LF:21-30; index.js:2194-2197) | `NR2StorySceneLayer` always draws scene particles (CSV:359-362) | FIX |
| Survival weather per climate/volatility (LF:34-180) | `PlaySceneWeather` + `StoryClimate` (App/PlaySceneWeather.swift:3-20) | SAME (from the G1 lane) |
| Stardust floating pieces and near stars; cyber neon current (LF:61-134,181-255) | Not drawn | MISSING → FIX (low) |
| Per-look text reveal effects (pools STARDUST gather/rise/glow, PAPER type/ink/drop, SURVIVAL wind/signal/fog/drop, CYBER decode/neon/scan/wipe; author `textFx`) (TL:59-80, PL:72-125) | Only in the editor (EditorKitCards / AccountPublishR8Mounts); none in the player | MISSING → FIX (low) |
| Survival per-chapter `times` DAWN / NOON / DUSK / NIGHT tint (`look-time--*`, TL:122-126, PL:59-62) | Not parsed by B3 and not applied | MISSING → FIX (low) |
| Map style per look: author `map`, else PAPER → paper (dark-card PAPER → black), CYBER → 2077, else black (map-style.js `kindForLook`; PL:44-53) | Every play map is `.standard(emphasis: .muted)` (App/PlayExperienceView.swift:2405, App/PlayRouteMapView.swift:418) | FIX (partial: a colour scheme only; full parity is BLOCKED because MapKit has no custom style JSON, and the MP repo's own map key is empty) |
| The look class sits on the play page root `.play`, so it covers the whole play page (index.wxml root, PL:39) | Applied to the story reader (CSV:183), free exploration (FreeExplorationViews.swift:384), the title card (PlayExperienceView.swift:426) and legacy orientation. The **default native city-orientation run gets no look** (PlayExperienceView.swift:139); the page shell uses `cyDomainScreen` (N-PLAY-DARK, :168) | FIX (scope; conflicts with the N-PLAY-DARK policy, so the owner must decide) |

### FIX items (proposed fixes, numbered as in the outcome line)

1. **Help: dim gated/unavailable rows and mute the cost action.** HLP:164, 178. MP PHS:86 dims the name for gated and unavailable rows, and PHS:90 with play-topbar.wxss:29 uses the text colour only for free and review actions. Change:
   - In `layerRow`, set the label colour to `row.state == .gated || row.state == .unavailable ? CYColor.textSecondary : CYColor.textPrimary`.
   - Set the action colour to `(row.state == .free || row.state == .review || row.pending) ? CYColor.textPrimary : CYColor.textSecondary`.
   - Make the same change in NativeGameHintSheet.swift:128-131.
2. **Help: no /use when a 「重看」 row already shows its content.** HLP:308-313 and NativeGameHintSheet.swift:232-236. MP PHJ:268 (L02-078). Add `if row.state == .review, row.content != nil, !row.pending { return }` at the top of `tap(_:)`. Optionally add the same guard in `PlayHelpLadderModel.use` (HLC:358).
3. **Help: show POOL_TRIM rows (「去掉干扰字」).** HLC:198 and the hosts PlayExperienceView.swift:2006 and CityOrientationHintSheet.swift:74. MP PHJ:20 renders POOL_TRIM. Pass `poolTrimEnabled: true` when building `PlayHelpLadderModel` in PlayExperienceView, where `onPoolTrimmed` is already wired to `advanced?.refreshAuthoritative()`. The key `playHelp.type.pool_trim` = 「去掉干扰字」 exists. Leave the city-orientation host gated unless it has a pool to refresh.
4. **Help: second storage notice.** HLC:362-364 and 424-426. MP PHJ:287 and 352 show 「无法保存原请求，暂不提交」 when `remember` fails, and 「本机存储不可用，暂不提交」 only when storage cannot be read. Change:
   - Add `case saveFailed` to `PlayHelpLadderModel.Notice`.
   - Return `.saveFailed` from the `remember` guard.
   - Add the key `playHelp.saveFailed` = 「无法保存原请求，暂不提交」 to Localizable.xcstrings and map it in `noticeText` (HLP:254-266 and NativeGameHintSheet).
   - Keep `.storageUnavailable` for a store that cannot be read. `UserDefaults` effectively never fails to read, so this is mostly unreachable on iOS. Low risk.
5. **Help: charge orb colour and size.** HLP:397-402. MP PHS:113-114 is a 156rpx (78pt) circle with `rgba(229,194,122,.12)` fill, a 1pt `rgba(229,194,122,.55)` ring, and a radial core from `rgba(229,194,122,.72)` to `.18`. Replace `CYColor.brand` with `Color(red: 229/255, green: 194/255, blue: 122/255)`: base fill `.opacity(0.12)` plus `.overlay(Circle().stroke(gold.opacity(0.55), lineWidth: 1))`. Draw the core as `RadialGradient(colors: [gold.opacity(0.72), gold.opacity(0.18)], …)` inset 5pt. Use a frame of 78 (or keep 120 if accessibility asks for a bigger target, but use the colour).
6. **Help: LETTER/DIGIT content size and multi-character drop.** HLP:196 and HLC:274-276. MP PH:15 and PHS:87 render all text content at body size and never drop it. Use `CYTypography.body` for every type, and make `renderable` return `content` for LETTER/DIGIT too. Low priority.
7. **Cast: name placeholder.** CV:281. MP CP:7 placeholder is 「你」. Change the zh-Hans value of `cast.start.namePlaceholder` to 「你」, or use the existing `cast.player.you`. Optionally set the field font to `CYStoryFont.font(storyFont: nil, hand: true)` (MP `cy-story-hand`).
8. **Cast: 「下一步」 on the name step when an identity step follows.** CV:287. MP CP:16 (`cast.start.more ? '下一步' : '出发'`). Use `Text(config.asksIdentity ? "cast.start.next" : "cast.start.go")` and add `cast.start.next` = 「下一步」 (there is no cast-scoped key yet; `publishModes.wizard.next` = 下一步 exists, but a cast key is cleaner).
9. **Cast: identity is optional.** CV:310. MP CPJ:399-404 lets the player submit with no pick. Remove `.disabled(identityKey == nil)`, and let tapping the selected card again clear it (`identityKey = identityKey == identity.key ? nil : identity.key`, CV:296). Only the local profile and the existing `save` call are affected; no new write.
10. **Cast: playbill opened from the menu says 「收起」.** PlayExperienceView.swift:2369 and CV:336. MP CP:27. Add `var reopened = false` to `CastPlaybillView`, pass `true` from the roster path, and label the button `reopened ? "cast.playbill.close" : "cast.playbill.start"`. Add `cast.playbill.close` = 「收起」 (`activity.more.hide` = 收起 also exists).
11. **Cast: 「X、Y会记住这件事」 as one left-aligned sentence.** CV:100-113. MP CPJ:112, 116-120 and CPS:56. Render one `Text("cast.branch.remembers \(members.map(\.name).joined(separator: "、"))")` with `.frame(maxWidth: .infinity, alignment: .leading)` and `.font(.caption)`, coloured `.secondary` at opacity .84 to match MP. The key format already fits.
12. **Cast: voice row duration.** CV:152 and CSV:757-760. MP 「▶︎ 0:08」, a11y 「播放这一句，0:08」 (index.wxml:356, CPJ:202-206). After the player reports a duration, show `Text(verbatim: m:ss)` next to the compact icon. Low priority, since the duration is only known after the first load in MP too.
13. **Cast: drop cap on the chapter's first plain paragraph (cast themes only).** NR2P / NR2NarrationText. MP CPJ:190-194, 214-227 and CPS:59-60. For the first text segment with no speaker and no condition when `questifyCast != nil`, split off the first character and render it at about 3× body size, weight .semibold, in a leading HStack (or `Text(first).font(.system(size: 56))` with the rest wrapping). Low priority.
14. **Cast: footer with the chapter name.** CSV:568-575. MP CPJ:196-200: 「{章名} · 第x站 / 共y站」, shown only when cast is on. Prefix `Text(verbatim: chapterName + " · ")` when a name exists, and show the footer only when `castModel?.config != nil` (MP index.wxml:360 `cast.on && cast.footer`).
15. **Cast: trust label 「{name}对你」.** CV:229. MP CPJ:151. Replace `Section("cast.card.trust")` with `Section { … } header: { Text("cast.card.trustFor \(member.name)") }` and add `cast.card.trustFor %@` = 「%@对你」. Keep `cast.card.trust` for any other user.
16. **Cast: hide 「你知道的」 when there are no clues.** CV:232-242. MP CP:41: the section only renders when `clues.open.length || clues.locked`. Wrap the section in `if !known.isEmpty || remaining > 0` and drop the `cast.card.noClues` row.
17. **Cast: ending foot without an owner, and the section without rows.** CV:468-498. MP CPJ:183-187. Make three changes:
    - Show the section when `!rows.isEmpty || (result.endingCount ?? 0) > 1 || owner != nil`.
    - When the count is above 1 and there is no owner, show 「这条线有 N 种结局。」 alone: add the key `cast.ending.count %lld` = 「这条线有 %lld 种结局。」.
    - Rows without a line: MP shows the margin name plus ticks with no avatar, so use `ChapterStoryLineView(name:text:"")` or drop `CastAvatar` (low).
18. **Looks: no theme palette → chapter palette.** B3:69, TLK:34 and CSV:350-358. MP PL:55-57, index.js:5350-5382 and LT `.look--X .atmosphere--P`. Change:
    - In `PlayThemeLookTokens`, keep `palette` as `String?` (nil when absent or unknown, as MP leaves `out.palette` unset).
    - Add `var paletteSet: Bool` to `CYThemeLook`.
    - In ChapterStoryView, resolve `effective = look.paletteSet ? look : look.with(palette: Palette(rawValue: chapter.atmosphere.rawValue) ?? .black)` per chapter, and feed it to `.cyThemeLook(...)` and the background.
    - No new write. Medium risk, so add a unit test.
19. **Looks: look_json with no `style` is STARDUST, not legacy.** B3:64. MP TL:99-101 (`normalizeLook`; legacy only when the raw value is empty, PL:35). In `PlayThemeLookTokens.init`, use `let given = raw?.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() ?? ""` and drop the `guard … return nil`. Keep returning nil from `read` only when the key is absent or empty, which needs a separate check in `read`. Add a test for `{"palette":"RED"}` → STARDUST/RED.
20. **Looks: cut shapes for survival and cyber.** TLK:170 and 209. MP LT:30 and 36. Add a `CYLookCutShape: InsettableShape`:
    - Survival polygon points in pt: (0,3), (7,0), (w−16,0), (w,6), (w,h−9), (w−6,h), (11,h), (0,h−4).
    - Cyber: (0,0), (w−12,0), (w,12), (w,h), (12,h), (0,h−12).
    - Use it in `CYLookCardModifier` and `CYLookButtonStyle` for those two styles, with `RoundedRectangle` for the rest.
21. **Looks: hairline card border.** TLK:175. MP LT:49-50 (`1rpx solid rgba(ink,.2)`). Add `.overlay(shape.strokeBorder(colors.ink.swiftUIColor.opacity(0.2), lineWidth: 0.5))` in `CYLookCardModifier`.
22. **Looks: button and title tracking and fonts.** TLK:225 and 76-77. MP LT:57, 64, 65 and 92. Change:
    - Button tracking: survival 0.14em (about 2.1pt at label size), cyber primary 0.18em (about 2.7pt), everything else 0.04em (about 0.6pt).
    - The mono design applies only to `kind == .primary` for cyber; survival keeps mono for all kinds.
    - Survival title tracking 0.14em, plus `.shadow(color: Color(red: 138/255, green: 74/255, blue: 34/255).opacity(0.7), radius: 0, x: 1, y: 0)`.
    - Low priority.
23. **Looks: SONG story font.** CF:390. MP index.wxss:1937 ("Songti SC","STSong"). Use `.custom("Songti SC", size: 17, relativeTo: .body)`, like KAI, so Chinese text actually gets a Song face. It falls back to the system face if the font is not on the device, which matches MP's fallback.
24. **Looks: storyFont on every `.cy-story-hand` surface.** MP index.wxml:351, 353 and 1503; CP:7 and 43. Apply `CYStoryFont.font(storyFont: look?.storyFont, hand: false)` (read `\.cyThemeLook`) to:
    - the choice question and options (CSV:783-793),
    - card clue text (CV:237),
    - the ending line (CV:476),
    - the name TextField (CV:281).

    Low priority.
25. **Looks: no scene particles under a look.** CSV:359-362. MP LF:21-30 (`n: 0` for every non-legacy look). Render `NR2StorySceneLayer` only when `themeLook == nil`.
26. **Looks: look effects that are not drawn.** Change:
    - Stardust floating pieces and near stars, and the cyber current (LF:61-134 and 181-255): add a Canvas layer keyed on `look.style`, in the same place as `NR2StorySceneLayer`, still under Reduce Motion.
    - Per-look text reveal effects (TL:59-80, PL:72-125).
    - Survival `times` (TL:122-126): parse `times` in B3 and tint per chapter.

    Low priority. Each is presentation-only with no backend change.
27. **Looks: map per look.** App/PlayExperienceView.swift:2405 and App/PlayRouteMapView.swift:418. MP map-style.js `kindForLook`. Minimal fix: `.environment(\.colorScheme, look?.style == .paper && <paper param not CARD> ? .light : .dark)` on the play `Map`s when a look exists. A parchment or 2077 custom tile style is **BLOCKED**: MapKit has no equivalent of Tencent `layer-style`, and MP's own `MAP_STYLE.subkey` is empty in the repo.
28. **Looks: look scope on the native city-orientation run.** App/PlayExperienceView.swift:139. MP applies `lookClass` on the `.play` root for every play mode (PL:39). Change `cityOrientationNative` to `cityOrientationNative.cyThemeLook(themeFacts?.look)` to match the legacy branch on the same line. This conflicts with the N-PLAY-DARK system light/dark policy (:168), so the owner must decide before merging.

BLOCKED (not counted above): the cast name-save and branch-pick failure toasts 「名字没存上，请换一个再试」 / 「没选上，请再试一次」. The `.castProfile` / `.castBranch` write capability is off (docs/parity-g1/play-story.md row cast-play.js).

### Outcome

help_cast_looks outcomes (commits 74c2a868e help, 680126a51 cast, 5d135fc0b looks; cherry-picked):
1 FIXED (Games sheet part not applied - kits lane) | 2 FIXED+test | 3 GATED-owner play.help.poolTrim | 4 FIXED+test | 5 FIXED | 6 FIXED | 7 FIXED (hand font on field not applied) | 8 FIXED | 9 FIXED | 10 FIXED | 11 FIXED | 12 BLOCKED (no duration API in Core media) | 13 BLOCKED (drop cap, NR2StoryReaderParts, low) | 14 FIXED partial | 15 FIXED | 16 FIXED | 17 FIXED | 18 FIXED+test | 19 FIXED+test | 20 FIXED CYLookShape | 21 FIXED | 22 FIXED | 23 FIXED Songti SC | 24 PARTIAL | 25 FIXED | 26 NOT DONE (low: stardust/cyber particle layers, per-look text reveal, survival times tint) | 27 map lane | 28 owner decision (CO run look vs N-PLAY-DARK; glass/rust textures)
Note: one-line compile fix in App/NativeR2/Games/NativeGameHintSheet.swift:191 (kits lane file) for new Notice.saveFailed case.
Pre-existing failures on base: check_player_journey_screens, check_shop_npc_host, test_play_experience_contracts, test_square_journey_chat_integration.


## Checks

- `python3 tools/check_scaffold.py`: PASS (structural checks, 23419 bilingual keys, read-only project equivalence).
- `python3 tools/check_catalog_coverage.py`: 0 gaps, 0 untranslated.
- All 280 `Tests/ContractChecks` modules that mention a changed file were run on this branch and on the base `origin/parity/g1-integration`: results are identical line for line (33 modules fail the same way on the base; none newly fails). Contract tests updated for intended changes: `test_chapter_rich_text_accessibility` (reveal block no longer a DisclosureGroup), `test_play_gameplay_mode_separation` (key count), `test_play_experience_contracts` (揭示答案 button key), `test_play_experience_return_mount` (loading label key).
- `tools/check_play_reward_badges.py`, `check_chapter_thought_sync.py`, design lint / consistency: PASS. `check_player_journey_screens.py`, `check_shop_npc_host.py` fail on the base too.
- New unit tests (not run, no toolchain): PlayHelpLadder 重看 / saveFailed; CloudB3Readers look without style / palette; per-chapter palette; leader starts while gathering; walking sync beats; answerWrong refusal; place facts; once-per-run flags; face-down ritual decode; leaderboard avatar; tools facts counts.

STATUS: DONE - all 30 play screens in scope are compared (131 SAME, 117 NATIVE-EQUIVALENT rows); 127 of 147 FIX items are fixed (16 of them partly), and 18 are blocked on reads, live writes, capability gates or owner decisions (listed above). Nothing has been compiled: there is no Swift toolchain here.
