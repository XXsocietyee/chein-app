STATUS: blocked - code is in and compiles; needs an appunit 01 result (`CheinUsageLiveTests`, `PlayerJourneyProductionTests`) and an owner decision on the D20 check card

# r17 port, lane A (L02 L06 L08 L04 L05 L01 L03 L07)

Branch `ui/r17-port-A`, cut from `ef699b748` (`ui/batch-team-1222`). Reference: chengyin `b6a9e3999`.

## CI

Lanes A-D compile together on `ui/batch-r17-1222` (NOTE.md, 16:20 UTC).  New tests are in shards 01, 02 and 03, plus core and cheinui.

| Run | Result |
|---|---|
| [51105997212](https://github.com/XXsocietyee/chein-app/actions/runs/51105997212) on this branch, before the note | refused by `gate / gate`; every other job skipped, nothing built |
| [51107733509](https://github.com/XXsocietyee/chein-app/actions/runs/51107733509) round 1 on `ui/batch-r17-1222` | cancelled from outside, no result |
| [51120119491](https://github.com/XXsocietyee/chein-app/actions/runs/51120119491) round 2 | cancelled from outside, no result |
| [51122713090](https://github.com/XXsocietyee/chein-app/actions/runs/51122713090) round 3, contains this lane | failed on one lane C import before Core and App were built; no error for lane A |
| [51134464431](https://github.com/XXsocietyee/chein-app/actions/runs/51134464431) round 4 at `783728bf5`, contains this lane | core: ran, 2 failures, none in lane A (`WP04OwnerDecisionGuardTests`, `R17L23DeadlineSettleTests`). cheinui: ran, 3 failures, none in lane A: `RoutingTests` (official pages owned twice), `lanesNeverBuildARawNavigationStack`, `pageScriptKeepsToItsOwnChannelAndReadsNothingPrivate`. appunit 02, 03, 04: ran, 54 tests failed; `R17PortVerdictAndStoryBadgeTests` and `R17L05FunnelTests` passed. The failures are in favourites, roam hosting, friend directory, design tokens, saved avatar, release audit (sign-up notice document) and author save: code this lane did not change. Two `PlayBranchHistoryFixtureHandshakeTests` cases timed out after 2 s waiting for a screen that hosts `PlayExperienceView`; this lane changed two other parts of that file, so probably timing, not proven. No run without the lanes has app unit results to compare with. appunit 01 (`CheinUsageLiveTests`, `PlayerJourneyProductionTests`): cancelled after 3 h (19:15 to about 22:15 UTC, the job limit is 180 min), **no result** |

## How a player reaches each screen

`NativeSessionRoot` (App/QuestifyApp.swift) mounts `CheinAppRoot`. A CheinUI page opens inside it; only a page id with a fixed session path goes through `NativeSessionDestination` → `MPParityDestination` → `MPReviewedPageScreen`.

| Key | Path |
|---|---|
| P1 | 票夹 / 票详情 开始游戏 (L13 `TicketViews`) → `play-session?topicId/activityId` → `L19GamesRoot` → `L19LivePlay` (data: `App/CheinDataL19GamesLive.swift`). Mounted by `CheinAppRoot`; it does **not** pass through `NativeSessionDestination`. |
| P2 | P1 → tap a station that has a kit → `L19LiveKitSheet` → `PlayLiveStationPage` → `PlayExperienceNodeView` → `PlayAdvancedView` → `NativeGameKits*`. So the kit screens are reachable from the L19 page too, not only through `SessionPlayRuntimeView`. |
| P3 | `chein://mp/<page>?...`, universal link or push → `NativeSessionLinkIntake` → `NativeEntryLandingView` → `MPParityPageEntry` → `MPParityDestination` → `MPReviewedPageScreen`. `pages/play/index` there opens `SessionPlayRuntimeView` → `PlayExperienceView` (chapter reader, run map, punch sheet). `NativeSessionDestination` itself never opens `pages/play/index`: its paths carry no id. |
| P4 | 我的 → 徽章 / 收集册 → CheinUI `badges` (L16 `BadgesPage`) and `p3-badge-wall` (L05 `AlbumBadges`), both live. `ObjectBadgeWallView` / `ProfileBadgesView` only by P3. |

## Items

| Item | What the player gets | Reachable screen | Result |
|---|---|---|---|
| L02 mixer, barter | both kits; in the mixer the clip with the missing track can now be played before answering | P2 `NativeGameBarterMixerKits.swift` | **Already there** (own kits, input contract, capabilities), lane copy dropped. Gap fixed: the launch line played audio only after a right answer |
| L06 distance and way to the start | 约 1.2 公里 · 步行 16 分钟 and the maps chooser on the start stop, before the run starts | P1 `L19LivePlay` + station sheet; P3 card at the end of the start's chapter | **Moved** to P1, **ported** on P3 |
| L06 refused start | 离这一站还有约 N 米, also when the server refuses | P1; P3 punch sheet | **Ported** (`PlayArrivalService`) |
| L06 location off at the start | 我已在现场 · 开启定位 comes first | P1 recovery page | **Moved**; the P3 punch sheet already had it |
| L06 inside 50 m | haptic and 你到了：X, once per stop, never arrives by itself | P1; P3 run map | **Moved** to P1, **ported** wording on P3 |
| L08 lost entitlement / ended run | full-screen state with 返回 | P2 `PlayAdvancedView` | **Ported**. The journaled action keeps its normal recovery (the lane cleared it) |
| L08 D20 check never arrived | nothing yet: the check card never appears | `PlayCheckRuntimeSection` (P2, P3) | **Resend rule ported and tested in Core, not visible. Needs an owner decision.** The card starts as an empty `Group`, so its `.task` never runs (EMPTY-GROUP.md row 33 on the batch branch). My first version of this table wrongly said checks now show on P2. The binding is in place; showing the card means moving that load to the station page, which adds a section players have never seen |
| L08 story badges | 剧情徽章 as its own group | P4 L16 and L05 | **Moved**; also on the P3 wall |
| L08 badge seen state | a code reused by two themes keeps two "new" marks | P3 `ObjectBadgeWallView` | **Ported**. The P4 pages have no "new" mark, so nothing to move |
| L08 verdict colours | readable 答对 / 答错 on light looks | P3 (P2 sets no theme look) | **Ported**, and widened to kraft, which the lane's rule skipped. Checked by calculation: ≥ 4.5:1 on all six grounds |
| L04 queue | nothing visible | app-wide `AnalyticsEventClient` | **Ported** onto the launch line's own queue: `rejected[]`, `clientNowAtSend`, unknown event names dropped. Only an event refused alone is counted, so one bad event never costs the good ones |
| L04 chapter events | nothing visible | P3 `ChapterStoryView` | **Ported**, sent once per run and account. P1 has no chapter gate, end or continue button, so there is nothing true to record there |
| L05 links | 去看看 keeps `ref`; a settle Moments card (`pub=1`) opens the public page; closing a shared link lands on 首页; 浏览其他主题 goes to 首页 | P3 | **Ported** |
| L05 reveal | one button, 查看票夹, landing on the new ticket | P3 topic page, only while purchases are on, so not in a v1 Release build | **Ported** |
| L05 iPhone quote reason | none | purchase screens | **Dropped**: v1NoPurchase has no purchase screen to show it on |
| L01 answer order | options stay in server order | P2 | **Test added**, no code needed |
| L03 | none | none | **Checked, nothing to do**. The lane's reasons were for `main`; on this line the reader does stop at an unfinished stop but always shows the station, the lock reason or 返回. The live Christmas pages never make sharing a condition |
| L07 | none | none | **Checked, nothing to do** (mini program package and bridge issues) |

## Contract notes for the integrator

- `chapter_enter`, `chapter_end_shown`, `chapter_continue_tap`, `tap_dead` are accepted by chengyin `b6a9e3999`, not by its `master`. They were added to `Tests/ContractChecks/fixtures/analytics_server_contract.json` with that source. `test_usage_events_server_contract.py` passes against `b6a9e3999` and fails against a `master` checkout until r17 is merged there. With an older server the queue drops those names and delivers the rest.
- Lane C (L22) edits the same event list and fixture; keep both sets.
- New server fields read, all optional: `errorCode` on `advanced/action`, `source` on `/api/medal/wall`, `rejected[]` on the analytics batch.
- `kit_fail` was not ported: nothing in the app sends it.
- `L19GamesData` has two new members with defaults (`l19Distance`, `l19Directions`); any wrapper must forward them, as `L19GamesUsage` does.
- P1 reads location through the run map's own session: foreground only, listed on the privacy page, never asks for permission.
- The commit `chore: 重新生成` can be dropped; re-run `tools/add_r17_port_a_localizations.py`, then `tools/generate_project.py`.

## Local checks

- `check_test_shards.py`: 0 errors. `check_scaffold.py`: only the known `team.network` and `team.stale`.
- Contract checks (`tools/contract_ratchet.py`): 318 failing on the base, 319 here. The one new failure is `test_the_copy_matches_a_backend_checkout_when_there_is_one`, run against a chengyin `master` checkout (see the contract notes); it passes against `b6a9e3999`.
- `check_missing_string_keys.py` and `check_catalog_coverage.py` no missing keys and no gaps, same as the base.

## Known gaps

- Nothing has been seen on a device.
- The full-screen state offers 返回 only, not 去报名. After closing, the P1 list reads the server again and shows sign-up or the ending.
