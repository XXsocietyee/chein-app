STATUS: in progress

# r17 port, lane A (L02 L06 L08 L04 L05 L01 L03 L07)

Branch `ui/r17-port-A`, cut from `ef699b748` (`ui/batch-team-1222`). Reference: chengyin `b6a9e3999`.

## How a player reaches each screen

`NativeSessionRoot` (App/QuestifyApp.swift) mounts `CheinAppRoot`. A CheinUI page opens inside it; only a page id with a fixed session path goes through `NativeSessionDestination` → `MPParityDestination` → `MPReviewedPageScreen`.

| Key | Path |
|---|---|
| P1 | 票夹 / 票详情 开始游戏 (L13 `TicketViews`) → `play-session?topicId/activityId` → `L19GamesRoot` → `L19LivePlay` (data: `App/CheinDataL19GamesLive.swift`). This page is mounted by `CheinAppRoot`, not by `NativeSessionDestination`. |
| P2 | P1 → tap a station that has a kit → `L19LiveKitSheet` → `PlayLiveStationPage` → `PlayExperienceNodeView` → `PlayAdvancedView` → `PlayKitScreen` / `NativeGameKits*`. **So the kit screens are reachable from the L19 page too**, not only through `SessionPlayRuntimeView`. |
| P3 | A link `chein://mp/<page>?...`, universal link or push → `NativeSessionLinkIntake` → `NativeEntryLandingView` → `MPParityPageEntry` → `MPParityDestination` → `MPReviewedPageScreen`. `pages/play/index` there opens `SessionPlayRuntimeView` → `PlayExperienceView` (chapter reader, run map, punch sheet). |
| P4 | 收集册 / 徽章 → CheinUI `badges` (L16 `BadgesPage`) and `p3-badge-wall` (L05 `AlbumBadges`), both live. The old `ObjectBadgeWallView` / `ProfileBadgesView` only by P3. |

## Items

| Item | What the player gets | Mounted screen | Plan |
|---|---|---|---|
| L02 mixer, barter | the two kits | P2, `NativeGameBarterMixerKits.swift` | already on the launch line (own native kits, input contract, capabilities); lane copy dropped, contract compared |
| L06 first arrival | distance to the start, navigation, distance on a refusal, 开启定位, 你到了：X | P1 `L19LivePlay` / station sheet; P3 chapter reader and run map | port to L19, plus the lane's own edits on P3 where the launch line lacks them |
| L08 story badges, seen state | 剧情徽章 as its own kind; seen per theme | P4 | port into L16 / L05 and the data layer; seen key only exists on the P3 wall |
| L08 lost entitlement / ended run | full-screen state, no endless retry | P2 `PlayAdvancedView` | port |
| L08 check resend | a D20 check that never arrived is sent again | `PlayCheckRuntimeSection`: P3, and P2 once bound | port, bind on P2 |
| L08 verdict contrast | readable 答对 / 答错 on light looks | P2 | port |
| L04 analytics queue | nothing visible | app-wide `AnalyticsEventClient` | port on top of the launch line's own queue rules |
| L04 chapter events | nothing visible | P3 `ChapterStoryView`; the L19 page has no chapter gate or chapter end | port on P3 |
| L05 links, close to home, wallet focus | shared links keep their source; closing a link lands on 首页 | P3 | port, no price or buy route |
| L01 answer order | options stay in server order | P2 | test only |
| L03, L07 | nothing | none | check only |
