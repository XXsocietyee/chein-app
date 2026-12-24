# Dead ends, ui-2 lanes (L08, L09, L10, L18, L21, my-projects, earnings, quest-cert)

Reading-only audit against the owner's rule E. No app code was changed.

## 1. Head and counts

- Batch branch `ui/batch-1222-b27`, head 684858dda (2026-12-23).
- Lanes done so far: L10.
- Counts: see the end of the run.

How Release draws the lanes (applies to every row):
- Release always builds an `AppSession`, guests included (`App/QuestifyApp.swift:159`), and registers every live provider for it (`App/QuestifyApp.swift:348` > `App/CheinDataLiveRegistry.swift:30`). So guests are "live" too.
- Both Release roots set `cheinSessionPage` (`CheinUI/Sources/CheinApp/CheinAppRoot.swift:331`). So a lane's preview branch is never drawn in Release.

## 2. Confirmed faults

| no. | page id | control | what happens in Release | file:line | way there | guest or signed in | smallest right fix |
|---|---|---|---|---|---|---|---|
| L10-1 | my-teams | 附近招募 tab: 附近队伍获取失败 · 轻点重试 | A guest gets the server answer "sign in" (`nearby.signIn`). The page shows it as a load failure. Every retry fails the same way, and no 登录 is offered. Dead row with a wrong reason. | `CheinUI/Sources/L10Teams/MyTeamsView.swift:410` (banner `:719-732`, retry `:724`); answer from `App/CheinDataL10TeamsLive.swift:104` | Roam tab > ticket 我的队伍 (`CheinUI/Sources/L01Frame/L01RoamTickets.swift:179` > `:238` `session.open("my-teams")`) > `L10Teams/Catalog.swift:97` `.live` > `:178` `MyTeamsView(live:)` > guest `phase = "signed-out"` (`MyTeamsView.swift:179`) > tap 附近招募 (segment `:105-114` > `switchTab` `:456` > `liveLoadNearby`) | guest | In `liveLoadNearby`, treat `nearby.signIn` like `live.isSignedIn == false` and show the existing signed-out 登录 branch (`MyTeamsView.swift:591`), as `PickupTeamsView` does (`L10PickupTeams.swift:151-154`). |

## 3. Candidates not reachable in Release

- L10 `TopicDetailView.swift:720` 确认终价 > topic-pricing: `TopicDetailView` is built only in the preview branch (`L10Teams/Catalog.swift:232`), which needs `hosted == false` (`Catalog.swift:87`). That never happens in Release (`CheinAppRoot.swift:331`).
- L10 old screens `subpackageRoam/my-teams/index` and `pages/team/join/index`: `.routed` comes only when not live (`L10Teams/Catalog.swift:104-115`). Release is always live.
- L10 sample branches (lobby, 已婉拒, pickup safety and share sheets, 解散 for table leaders, 举报, `L10ShareSheet`, `L10InviteSheet`): `live == nil` or preview only. `L10TablesLeader` is adopted by no App type (`L10TablesModel.swift:427`).
- L10 live share and copy are real: `L10TeamShareButton` is a `ShareLink` (`TeamCreateView.swift:413`). `L10CopyChip` writes the pasteboard (`Support.swift:1499`). Team writes are admitted (`Core/ChinaReviewedRouteCapability.swift:1911-1914`, `App/ReviewedPlayerWriteLeases.swift:190-194`).

## 4. Not settled

- L10 `MyTeamsView.swift:1023` `faceStack` draws the fixed prototype faces `L10Faces.all` (`Support.swift:353`) on live team and nearby cards (`:843`, `:902`, `:969`). Do stock placeholder faces on real teams count as sample data? If yes, use `L10Avatar(name:)` with no picture, as `TeamLiveViews.swift:704` does.
- L10: a guest who opens a team invite link loses the code. The look-up runs only when signed in (`MyTeamsView.swift:174-176`). Is this accepted design?
