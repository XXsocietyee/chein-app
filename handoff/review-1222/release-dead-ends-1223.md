# Release dead ends — audit 2026-12-23

Reading-only audit of rule E ("no dead buttons, fake success messages, sample data or 暂未开放 dead ends in Release").
No app code was changed.

## 1. Summary

- Head used: `6a3bb1682` (branch `ui/batch-1222-b26r`, commit date 2026-12-22).
- Date of audit: 2026-12-23.
- Counts: 1 confirmed faults, 11 candidates not reachable in Release, 3 not settled.
- Work in progress: lanes are added one by one. Still to come: ui1a, ui1b, ui2, ui3a, ui3b.

### What decides reachability in Release (checked)

- In Release an `AppSession` always exists (App/QuestifyApp.swift:53-62). `NativeSessionRoot.init` calls `CheinDataLiveRegistry.register` (App/QuestifyApp.swift:348), which registers every lane provider for guests and signed-in players alike (App/CheinDataLiveRegistry.swift:10-56).
- So in Release `CheinData.liveFlag` is true, `samplesAllowed` is false, and `showsSample` is false for every page (`releaseSamplePages` is empty, CheinUI/Sources/CheinRoute/CheinData.swift:23-37). The comment "guest shows the prototype fixtures" (CheinDataLiveRegistry.swift:4) is out of date.
- Page ids in `nativeWhenLive` never open the old App/ screen in Release, guests included (CheinRoute.swift:181-183).
- `CheinUnservedFeature.isShown` is false in Release. `CheinDataFixtureWorld` is Debug only.


## 2. Confirmed faults

### ui-1

Lane audit still running.

### ui-2

Lane audit still running.

### ui-3

Lane audit still running.

### games

| no. | page id | control (its label) | what happens in Release | file:line | way there (tab > page > tap, with file:line of each step) | guest or signed in | smallest right fix |
|---|---|---|---|---|---|---|---|
| 1 | journey-xmas-city (opens xmas-hunt) | Route card after 选择这条路线 (the flip card, a11y label 出发 / "Go"; any tap) | The hunt never opens. The tap pushes `xmas-hunt`. In Release that page sends itself back to `journey-xmas`, so the player gets the 选一座城 city list again, pushed on top. Each try repeats the loop. Chain: tap `l05.open("xmas-hunt")` (L05Journey/JourneyXmas.swift:614) > L05 bridge pushes the frame (L05Journey/Flow.swift:104-107) > `L05Entry.resolve` default `.local` > `L05ExternalPage` (Flow.swift:183) > `CheinRoutedPage`: no `path(for: "xmas-hunt")`, so `CheinRoute.view` (CheinRoute/CheinRoute.swift:314-321) > L19 lane `L19GamesRoot` (CheinApp/CheinAppRoot.swift:112-117) > `L19Stage`: `L19Games.entry` gives "journey-xmas" because `!CheinData.samplesAllowed` (L19Games/Catalog.swift:78) > `pathUnlessNative("journey-xmas")` is nil because it is in `nativeWhenLive` (CheinRoute.swift:164, 181-183) > `L19Games.nativeEntry` > `CheinRoute.view("journey-xmas")` (Catalog.swift:89-92, L19Root.swift:76-84) > `L05JourneyFlow` (CheinAppRoot.swift:78) > live `.local` (Flow.swift:37) > `JourneyXmasPage` (Flow.swift:174). The real hunt (`PlayerChristmasRoutes` > `XmasHuntHomeView`, App/QuestifyApp.swift:547-548, 638-644) is reachable from nothing in Release: its only mapping is `path(for: "journey-xmas")`, which is skipped while live (CheinRoute.swift:182), and `RoamMapHomeView` (the other host of `XmasHuntHomeView`, App/NativeR2/MapHome/RoamMapHomeSheet.swift:90) is built only in DesignFixtures. | CheinUI/Sources/L05Journey/JourneyXmas.swift:612-614 (trigger), CheinUI/Sources/L19Games/Catalog.swift:78 (redirect) | Deep link `chein://mp/subpackageJourney/pages/xmas/index` > `CheinOpenRequest(page: "journey-xmas")` (App/NativeSessionLinkIntake.swift:101-105); or 漫游 > passport 官方路线 tile (L04Passport/PassportPage.swift:250) > official-routes, the 圣诞寻树 stamp, always drawn (L03RoamLive/OfficialViews.swift:95, 142) > journey-xmas (JourneyXmasPage, Flow.swift:174) > city card (JourneyXmas.swift:152-155) > journey-xmas-city, live `.local` (Flow.swift:37, 175) > route row (JourneyXmas.swift:458, `pick` 627-634 sets "picked") > 选择这条路线 (JourneyXmas.swift:529-531 sets "chosen") > flip card shown (JourneyXmas.swift:320-323) > tap (JourneyXmas.swift:614) | Both. `L05JourneyData` is registered for every session (App/CheinDataLiveRegistry.swift:24, App/CheinDataL05JourneyLive.swift:277), and `l05Xmas` needs no account (CheinDataL05JourneyLive.swift:64-76). | In the live app the flip opens the existing real hunt instead of `xmas-hunt`: `sessionPage("subpackageJourney/pages/xmas/index")` (= `PlayerChristmasRoutes` / `XmasHuntHomeView`), the same way L05 already opens `.session` pages (Flow.swift:157-160). If that screen is not wanted, hide 选择这条路线 and the flip in the live app. Do not add a new page. |

## 3. Candidates not reachable in Release

- theme-picker, whole page (L19Games/L19ThemePicker.swift; sample themes `L19Content.themes` line 24; fake 重试 `Task.sleep` then "normal" at 224-236) — nothing in the live app opens it. No other lane links "theme-picker" (only L19 files). Inside L19 it opens only from `worldMore` (L19ThemePicker.swift:136), which needs `L19ThemePicker(world: true)`, built nowhere (the only constructor is L19Root.swift:185). The `--open-page` / `chein://page/` entries are DEBUG only (App/AppSession+DeepLink.swift:66-108).
- theme-editor, fake save (`finishSave` waits 0.9 s, then `lookSaved` with no server call, L19Games/L19Model.swift:597-607) — opened only from theme-picker (L19ThemePicker.swift:467), `editTheme` (L19Model.swift:548-554, called nowhere), and the tools sheet 外观与配色 (L19Sheets.swift:171-173). The tools sheet opens only from `L19HUD` (L19Chrome.swift:609-610), and `L19HUD` is used only in `L19PlaySession.swift:318, 532` (excluded, created nowhere).
- play-nav (L19Games/L19TurnNav.swift) — opened only from theme-picker (L19ThemePicker.swift:475) and `openWorldTurnNav` (L19GameGuard.swift:59-61, called nowhere).
- play-session local game shell, play menu, team panel and its 队伍广播暂时不能发送 (L19TeamPanel.swift:155, 687), `samplesAllowed ? "journey-report" : "play-recap"` (L19PlayMenu.swift:754) — in Release `localGameAllowed` is false without a `theme` param (L19Model.swift:329-334). `L19GamesRoot` drops `theme` from outside links (L19Root.swift:9-12, CheinAppRoot.swift:116). So `gatePlaySession` sets `livePlayGated` (L19Model.swift:364-369), and `accept` turns it off only for an active run, which draws `L19LivePlay` (L19Model.swift:987-990, L19Root.swift:157-164). `L19GameShell` is never drawn for play-session.
- play-session live pages (`L19LivePlayGate`, `L19LivePlay`, `L19LiveStopSheet`, `L19FinishRecordView`, `L19PlayRecoveryView`) — checked, no fault. Every button calls the live provider (L19Model `liveArrive` / `liveScan` / `liveAnswer` / `loadLivePlay`) or opens an owned page (login, activity-detail, participation-list, journey-report). Share uses a real `ShareLink` and is hidden while there is no link (L19FinishRecord.swift:127-136, 214-219). 暂不能提交 (L19LivePlayGate.swift:79) is shown only when the server says `canSubmit == false`, so it is an honest disabled state.
- play-story / play-chapter host pages (L19StoryFork.swift:413-431) — Release shows 链接已失效 by design, and no live control links these ids. The live run opens the fork sheet and the chapter cover directly.
- xmas-intro / xmas-hunt local pages (L19Games/L19Xmas.swift, sample trees) — in Release `L19Games.entry` always returns "journey-xmas" (Catalog.swift:78), so `L19XmasIntro` / `L19XmasHunt` (L19Root.swift:189-192) are never drawn. `L19Empty(noCity)` (L19Root.swift:85-88) is not reached either, because `nativeEntry` always resolves "journey-xmas".
- journey-xmas-city 继续 in the resume row (JourneyXmas.swift:444-446, same loop as fault 1) — the "resume" state is never set in the live app. Pushed frames start at "normal" (Flow.swift:106).
- `PlayerChristmasRoutes` / `XmasHuntHomeView` (App/QuestifyApp.swift:547, 638-644; App/NativeR2/MapHome/RoamMapHomeSheet.swift:90) — no Release path opens them (see fault 1). Their internals are not audited.
- City channel / lobby / pet over City Orienteering (L19CityChannel*.swift, L19CityLobby*.swift `samplesAllowed` 277, L19CityPlay.swift:312, L19CityPet*.swift) — drawn only over orienteering / orient-world in `L19GameShell` (L19GameShell.swift:241-248), which the App Store build replaces with `CheinUnavailable` (L19Root.swift:171-180).
- 图鉴 count `l05XmasSampleLit` is always 0 in Release (JourneyXmas.swift:225, 664, 690) — this is not a visible fault today. The only writers of `XmasCardStore` are the App XmasHunt views, which are unreachable, so no player has a card to show.

## 4. Not settled

- City games in TestFlight (L19Root.swift:174-176, `cityGameAllowed` via `CheinCityGames.previewBuild`). In TestFlight a signed-in player gets orienteering / orient-world with the app's own overlays: `L19TeamPanelOverlay` / `L19CityCorner` and the channel (L19GameShell.swift:241-248). Question: in TestFlight, does `L19CityPlay.shared.available` turn on, and does the team panel ever show its broadcast field without a play scope (`info` is `.empty` without a scope, L19TeamPanel.swift:281-284)? Only matters for TestFlight, not the App Store.
- journey-xmas-city content (L05Journey/XmasData.swift:30 `L05Xmas.cities`, fixed trees, routes, fees and addresses; used by JourneyXmas.swift:128, 240). The live adapter only supplies per-city counts from the bundled `XmasHuntCatalogSource` (App/CheinDataL05JourneyLive.swift:64-76). Question: is `L05Xmas.cities` the same content as the bundled catalogue (same city ids, routes and trees)? If not, the city route page shows prototype data as real.
- Home 季节限定 tile and city chips (L02Discover/HomeFeed.swift:516, 687, 753) lead to the same loop as fault 1 (xmas-intro / xmas-hunt > journey-xmas). The tile also shows fixed counts from `L02XmasCities` (L02Discover/Fixtures.swift:151). This belongs to the L02 lane. Question: is `L02HomeFeed` drawn for a Release user (L01 `HomePage` shows its own season block only when `isSample`, L01Frame/L01HomeA1.swift:58)?
