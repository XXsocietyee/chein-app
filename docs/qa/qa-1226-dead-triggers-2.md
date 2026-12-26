# QA-1226 G: false success, dead closures, pages without a retry (second report)

Branch `qa/1226-dead-triggers-2`, cut from `origin/qa/1226-dead-triggers` at `ff760347e`. I found everything here by
reading the code. I did not run the app (no simulator on this runner). Which pages are real is worked out in
[`qa-1226-reachable-pages.md`](qa-1226-reachable-pages.md). Each tap path below starts from a root named there.

P1 = a page or flow cannot be used, data is lost, or the player is told something was saved that was not. P2 = wrong,
but there is a way round. P3 = minor, and everything on screens with no tap path.

## Refresh on batch 34 (2026-12-26, `c2c59fb381`)

- **New finding: F41 (P2)**, below. A later change undid the repair of F29.
- **`test_empty_host_triggers` fails on purpose** with one line, `App/PlayerGapViews.swift:551` (`TeamTrailRows`). It is
  the part F41 is about, so it is not put on a list. Once F41 is repaired, the line belongs in `ALLOWED` if the rows
  still draw nothing before the first read: their own triggers matter only while a row is shown.
- **Repaired:** F25, F27, F28, F33, F34 (first report), F40 (`8f72c815c5`, #1444) and suspicion S9 (`c34dd9d83a`, #1454:
  "saved" is said only when a running clock was saved). **Open:** the other 33 findings, S10.
- **`check_unfilled_closures.py` was wrong in one case and is repaired.** It reported `L01RoamStateBox.action`
  (`CheinUI/Sources/L01Frame/L01Roam.swift:1243`). That view only hands the closure to `L01TabState`, which draws no
  button while it is nil, so there is no dead control. The checker now follows such a hand-over, for optional closures
  and views it has read; two tests cover the hidden and the shown case. The tree still gives the 14 listed hits.

## Summary

- **The first report's severities were too high.** Its 39 findings all sit in old `App/` screens. With the shipped
  routing:
  - 17 have no tap path, or only a hand-made link;
  - 11 are reached only through old pages that a **venue door code**, the **sign-up sheet** or a **merchant member's
    profile** opens.

  With that, no first-report finding stays P1. Eleven stay P2, because the old copy fails and the native page is the
  way round. The rest are P3 (table below).
- **New findings on reachable pages (F40+): one P3, no P1 or P2.** The native CheinUI pages already hide a control
  whose action is missing. They also show writes only after the answer, or take them back with a message. I checked
  four patterns:
  1. default no-op closures;
  2. false success;
  3. loads without a retry;
  4. suspicion S8.
- **S8 is not a fault.** All four pages set `.ready` only together with their data. See "Suspicion S8" below.
- **New contract check:** `Tests/ContractChecks/check_unfilled_closures.py` with `test_unfilled_closures.py`. It fails
  when a view in CheinUI/Sources or App/ shows a control that calls a do-nothing default closure no caller fills in.
  Results are under "Tests run".

## F1–F39 with the column "reachable"

Tap-path roots used below (see the reachable-pages report, §4):
- **door code**: 首页 › 扫一扫 (or the system camera) › a venue door code. It opens the old 主题详情 (`TopicDetailView`)
  or, for a play, the old play page (`PlayExperienceView`).
- **sign-up sheet**: native 活动详情 › 报名. It opens the old `SessionRegistrationSheet`.
- **merchant profile**: any member row › 主页 of a member who is a merchant. It opens the old `PublicMerchantHomeView`.
- **hand-made link**: a `chein://mp/<page>` link or code that nothing in the app produces.

Chains marked *(static)* follow type references, which I checked at the first steps (for example
`ActivityDetailView.swift:88` opens the organiser's old club page). Chains marked *(page literal)* pass through a page
string another old screen names; those may not be a tap at all.

| F | Old sev. | New sev. | Reachable |
|---|---|---|---|
| F1 club 扫码 tile | P1 | P2 | door code › old 主题详情 › an activity › its organiser club (old `ClubDetailView`) › 管理 › 扫码 *(static)*. Way round: the native club page's own tools |
| F2 club create, step 3 | P1 | P3 | the creation wizard `ClubOperationsView`: none found. The form also sits in the old club page's owner workspace (`ClubDetailR8Destination` › `ClubOperationsWorkspaceView`), which the stepped create flow does not use |
| F3 official attendance | P1 | P3 | hand-made link only (`pages/activity/official-organizer/index`, `official-mine`). The player event page is native L11 `official-detail` |
| F4 director board | P1 | P2 | door code › … › old club page › 治理 (`ClubGovernanceReadView`) › director block *(static)*. Way round: the native 活动导演台 (L09 `club-director`) |
| F5 template detail | P1 | P3 | door code › old play page › *(page literal `subpackageMember/character/index`)* › `PlayerJourneyRouteDestination`. Native 我的模板 is L17 |
| F6 order bundle page | P1 | P2 | sign-up sheet › order detail (`ProfileOrderDetailView`) › bundle row *(static)*. Way round: 我的 › 订单 (native L13) |
| F7 participation bundle | P1 | P3 | *(page literal)* chain only, as F5 |
| F8 condition editor | P1 | P3 | none found |
| F9 attribute author | P1 | P2 | door code › … › old club page › 发布项目 (`SessionClubProjectLaunchView`) › `ProjectEditView` › attribute author *(static)*. Way round: native 我的项目 / L18 editor |
| F10 roam arrival sign-up | P2 | P3 | `RoamLiveSessionView`: none found. `OfficialEventDetailView`: hand-made link only |
| F11 passport official card | P2 | P3 | none found (the old passport is not reached; native passport has its own 官方活动 tile) |
| F12 ban / transfer card | P2 | P2 | door code › … › old club page › 治理 › member card *(static)* |
| F13 director ops | P2 | P3 | inside F4 |
| F14 plan fallback | P2 | P3 | inside F4 |
| F15 team takeover | P2 | P3 | inside F4 |
| F16 coop chapter list | P2 | P3 | only through `CooperationBrowserView` (coop, merchant center off) |
| F17 coop invites | P2 | P3 | as F16 |
| F18 merchant projects | P2 | P3 | none found (merchant center off) |
| F19 merchant apply | P2 | P3 | none found |
| F20 city-node row | P2 | P2 | merchant profile › 城市节点 row *(static)* |
| F21 topic 组队 card | P2 | P2 | door code › old 主题详情 › 组队 card. Way round: native topic-detail / L10 |
| F22 place to-dos | P2 | P2 | as F9, inside `ProjectEditView` |
| F23 unified search | P2 | P3 | hand-made link only (`pages/search2/result/index`) |
| F24 POI extras | P2 | P3 | only through the city-orientation lobby (skipped game) |
| F25 Christmas entry | P2 | P3 | **repaired** (`7081b8a7f2` (#1454)). none found (old map home not reached; native `journey-xmas` is live) |
| F26 article images | P2 | P3 | none found |
| F27 team backpack | P2 | P2 | **repaired** (`d2549d7071` (#1326)). door code (team play) › old play page › 背包 *(static)* |
| F28 finished chapters | P2 | P2 | **repaired** (`7081b8a7f2` (#1454)). door code › old play page *(static)* |
| F29 team trail | P2 | P2 | **open again: F41.** door code › old play page › 带队 block *(static)* |
| F30 invoice row | P2 | P3 | none found (old `SettingsView` not reached; native settings has invoices) |
| F31–F39 | P3 | P3 | F33 and F34 **repaired** (#1326, #1454). F33, F34 door code › old play page; F39 door code › old 主题详情 (hidden on iOS anyway); F32 merchant profile › owner › post; F36, F37 hand-made link; F31, F35, F38 none found |

## New findings (F40+)

### P1

None.

### P2

**F41. Old play page: the team location block never appears, except in city orientation (F29 again).** (games)
- `App/PlayLiveTeamTools.swift:77-80` and `:87-94`: `TeamTrailRunMap` starts the trail only when
  `model.gameplayMode == .cityOrientation`, but `:83` hands its trail to the whole page in every mode. The page always
  has the modifier (`App/PlayExperienceView.swift:544`).
- `App/PlayerGapViews.swift:405-406`: `TeamTrailSection` shows a handed-over trail and starts none of its own. So on any
  other event play nobody reads the trail, `host.model` stays nil and `TeamTrailRows` (`:551`) draws nothing.
- Its own branch (`:408-411`) has the fault of F29 as well: `.task` hangs on rows that are empty until that task has run.
  Only design fixtures reach it today.
- History: repaired by `7081b8a7f2` with a placeholder row, undone by `95452e2897` (#1454) and `79189af928` (#1518).
- Tap path: a venue door code of a team play › old play page › 带队 › team location (static, as F29). Way round: the native
  play page, which starts its trail for every event (`PlayLiveTeamVisit`, `App/PlayLiveTeamTools.swift:52-59`).
- What the player sees: no consent question, no 开始共享, no teammates.
- Smallest repair: drop the `gameplayMode` condition in `TeamTrailRunMap.activityID`
  (`test_games_live_team_1226.py` names that text and changes with it). Also put the `.task` of the section's own branch
  on a view that is always there.

### P3

**F40. Roam map: an unreadable roam history shows as "no recent roams".** (ui-1, roam) **[repaired by `8f72c815c5` (#1444)]**
- `CheinUI/Sources/L03RoamLive/RoamMapView.swift:208-213`: `livePast = []` for `.empty`, `.failed` and `.loading`
  alike. The page mode only looks at the routes read (`:216`).
- The App side reads a local file (`App/CheinDataL03RoamLiveLive.swift:118-130`), so `.failed` is rare (an unreadable
  or corrupt history file).
- What the player sees: the 最近 part of the map dock is empty, as for a new player, with no error and no retry. Pull
  or leaving and coming back reads again.
- Smallest repair: keep `livePast = nil` (or a small "读取失败 · 重试" row) on `.failed`.

## Suspicions (not proven by reading)

- **S9: play page, 保存并退出 (save and exit)** (**repaired** by `c34dd9d83a`, #1454). `App/CheinDataL19GamesLive.swift:49-53` returns `true` without pausing
  the run in three cases:
  - there is no play runtime for the scope;
  - the player cannot manage the run (`!runtime.canManageRun`, a team member who is not the leader);
  - the clock is not running.

  `L19Model.saveAndExit` (`CheinUI/Sources/L19Games/L19Model.swift:1346-1351`) then shows 已保存，下次从这里继续 and
  leaves. For a member of a team run the team's clock keeps going, so "saved" may overstate it. I could not prove
  what the server keeps for that member.
- **S10: old topic page, 收藏.** `App/TopicDetailView.swift:2016-2022` shows 已收藏 for `.sending` and
  `.awaitingReadback` as well as `.confirmed`. It is reached by a door code. If `.sending` can come back before the
  server answered, the toast comes early. The flip is undone only on `.rejected` and the default case, not on a later
  read-back.
- **Carried over:** S1–S7 of the first report all sit in old screens. By the reachable-pages method:
  - S1 sits under the door-code chain (old club page › 带队进度);
  - S4 sits under the native play-session › station page (`PlayLiveStationPage` › `PlayKitScreen` ›
    `NativeGameAccusationKit`), so it is the one with a real tap path. It still holds no proof of harm;
  - S2 and S3 are reached only through coop and merchant entries (merchant center off);
  - S5 is reached only through the city-orientation lobby (skipped);
  - S6 and S7: none found.

## Suspicion S8, settled

The four CheinUI pages hang `.task` and the toolbar on a `switch` whose `.ready` case draws nothing without data. In
each, `.ready` is set only together with its data, and the data is never set back to nil while `.ready`:
- `L08Clubs/MeetupAlbumPage.swift:364-367`: `album = value; … phase = .ready`. No other write to `album`.
- `L18Publish/Studio2InviteModel.swift:467-471` (`lobby`) and `:633-634` (`invitation`): set before `.ready`, never
  reset.
- `L18Publish/Studio2PublicStore.swift:105-106`: `apply(read)` then `.ready`. `syncAccount()` (`:195`) clears
  `snapshot`, but each caller (`:96`, `:116`, `:271`) then runs `load()`. On the main actor, `load()` sets `.loading`
  before its first suspension, so no frame is drawn with `.ready` and no snapshot.

So S8 is not a fault today. It would become one only if a later change sets `.ready` before the data.

## Pattern 1 in detail (default no-op closures)

`check_unfilled_closures.py` lists 14 hits over CheinUI/Sources and App/. None is a live dead control:
- 4 in CheinUI: the control is never drawn (`L03Map.onTeam` without `teams`, `OfficeSheet.onConfirm` without
  `showsConfirm`, `L10Status.onSecondary` without `secondary`), or the hook is extra (`L14PrimaryButton.onMissing`).
- 2 in reachable App screens:
  - the play HUD's 撤回 tag button (`App/PlayHUD.swift:1130-1138`) would hide a tag without telling the server, but its
    only caller (`PlayHUD.swift:394`) passes no `summary`, so no tag row is drawn;
  - `PublishingOptionsPicker`'s 完成 also runs the filled `onConfirm`.
- 8 in App views that have no live caller at all (only previews or design fixtures).

Environment actions:
- **Closure-typed keys:** CheinUI has 19 with a nil or no-op default. The eight non-optional no-op ones are close or
  dismiss actions of sheets and lanes (`laneDismiss`, `l04SheetClose`, `l18StageClose`, `l01Dismiss`, `l10Close`,
  `topicClose`, `officeSheetDismiss`, `l05DismissSheet`). Each is set by at least one presenter. I did not trace every
  use to its presenter.
- **Data-provider defaults** that return nil: the pages already hide the control (for example the order consent row,
  `L13Orders/OrderDetailView.swift:624-626`, and the message-list swipe actions, `L06Messages/U3ImListData.swift:15-22`).

## Pattern 2 in detail (false success)

- **CheinUI:** I swept for ignored write results (`_ = await`, `try? await`, a bare `Task { await x.write() }`) next to
  a toast, `say`, `report` or a check mark. The few hits are all handled:
  - shown only on samples (the L13 consent and follow toggles);
  - followed by a read-back;
  - or optimistic with an undo and a failure toast (`L06Messages/U3ImListView.swift:478-491`).
- **Old screens that live pages embed:** the sign-up sheet, the station page, self-play and the old topic and play
  pages have no unhandled write in that sweep. The two open questions are S9 and S10.

## Pattern 3 in detail (no error state / no retry)

- I swept CheinUI for `.failed` mapped to an empty list and for 加载失败-style states with no action near them.
- Only F40 is live. The others are one of:
  - sample-only states (`L17Topics/Earnings.swift:583`, `L11Checkout/L11OfficialOps.swift:710`);
  - pages with no app provider (`L15Account/MinorScreens.swift:756`, no `L15MinorData` in App);
  - states that already have 重试.

## Tests run

All run on this branch, Linux, Python 3:
- **The new test:** `python3 -m unittest Tests/ContractChecks/test_unfilled_closures.py` passes all 12 tests (8 unit, 4
  tree) in 83 s. The tree scan reads about 9000 Swift files, so it is the slowest module of its kind.
- **The neighbour:** `python3 -m unittest Tests/ContractChecks/test_empty_host_triggers.py` passes (6.5 s).
- **Other neighbours:** test_l15_no_task_on_empty_group, test_dead_ends_account_1224, test_dead_ends_frame_28,
  test_u3_dead_ends_a_1224, test_u3_dead_ends_b_1224 and test_u3_empty_loaders_1224 ran 72 tests with 1 failure:
  `test_u3_dead_ends_b_1224.OrderJoinClubTests.test_join_club_opens_the_organisers_club_or_is_not_drawn`. It asserts
  text in `App/CheinDataL13OrdersLive.swift`, which this branch does not touch, and it is in the ratchet's failing list
  below.
- **Full contract ratchet** (as CI runs it): `python3 tools/ci/contract_ratchet.py 303` ran 7448 tests, with 241
  failures, 62 errors and 56 skipped. That is 303 failing against the ratchet of 303, so it passes (exit 0). Neither
  `test_unfilled_closures` nor `test_empty_host_triggers` is in the failing list. It took 6 min 7 s.

## Covered and not covered

**Covered:**
- Routing:
  - `CheinRoute.swift`, every `cheinSessionPage` call in CheinUI/Sources;
  - the lane gates listed in the reachable-pages report;
  - `NativeSessionDestination`, `NativeSessionLinkIntake`, `NotificationTapPage`, `NativeEntryLandingView`;
  - every App `CheinData*Live*.swift` file that hands an App view to a native page.
- Patterns 1 to 3 over CheinUI/Sources (all native pages) and over the App screens that are reached.
- S8.

**Not covered:**
- Taps inside old screens are inferred from type references. I did not prove each one, so a reachable chain may
  over-state what a player can tap.
- App views handed over only through `NativeSessionServices` environment closures were not followed.
- `Core/`, `CheinHost/` and `LiveActivityWidget/` were not swept.
- Refused writes are left to branch `qa/1226-server-answers`.
- **Skipped by rule:** dice story play, Monopoly, Mist and Orienteering. Chains through the city-orientation lobby were
  dropped for the same reason.

**Security:** none found.
