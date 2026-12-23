STATUS: done - code `93b366c9e`, tests of this lane green in run 51134464431 (round 4 in `ROUND4-FAILURES.md`)

## Action for the integrator: `ui/batch-r17-launch-wip-1222` (read at `28a50c04a`)

The r17 work now ships from `ui/batch-r17-launch-1222`, which has its own versions of L09-L14, not a merge of this branch. No test run
exists there yet, so "done" above is about this branch only. Compared by reading, not by running:

- **L09: a locked ANSWER hint stays locked.** `PlayHelpLadderModel` reads the ladder once, when the stop opens. After a wrong try, or
  after the wait has passed, the row still says 「先试一次或 N 秒后」 until the player leaves the stop and comes back. This branch re-reads
  with `refreshLocks()` (`Core/PlayHelpLadder.swift`), called when the hint panel or sheet opens (`App/PlayHelpLadderPanel.swift:129`,
  `App/NativeR2/Games/NativeGameHintSheet.swift:99`) and after a refused answer (`App/PlayExperienceView.swift:2093`). It is missing there.
- L09, smaller: a cooldown still running when the play page is opened again is not shown there (this branch takes it from the read's
  `retryAfterSec`). The server still refuses the answer.
- Present there: L11 direct send of `SUBMIT_ACCUSATION`, slots and close hint; L14 kits; L13 and L10 mounts with the wrapper forwards;
  L12 finish page. The next-route price is behind `MPCommerceGate.purchasesEnabled`. All 48 strings of this lane are there.

# r17-port-B

Base: `ef699b748` (`ui/batch-team-1222`). Lanes: L11, L09, L14, L13, L10, L12, and the backend contract R3A.

## Where a player really plays

```
QuestifyApp.appRoot → NativeSessionRoot → CheinAppRoot
  ├─ CheinUI pages → "play-session" (activityId / topicId: L13 ticket 开始游戏, L05 seats, L17 topic)
  │    → L19GamesRoot → L19LivePlay                                                    [A: run page]
  │         ├─ plain station (arrive / scan / answer)  → L19LiveStopSheet               [B: plain station]
  │         └─ kit station (advancedConfig, photo …)   → L19LiveKitSheet
  │              → L19GamesLive.l19StationPage → PlayLiveStationPage
  │              → PlayExperienceNodeView → PlayAdvancedView → PlayKitScreen / NativeGameKits*  [C: kit station]
  │    → L19LivePlayGate success / ended → L19FinishRecordView                          [D: finish page]
  └─ NativeSessionDestination → MPParityDestination(.screen "pages/play/index")
       → MPReviewedPageScreen → SessionPlayRuntimeView → PlayExperienceView
       → PlayExperienceNodeView (the same view as in C)                                 [E: old run page]
```

So `PlayExperienceView` (E) is only reached from links and secondary pages, but `PlayExperienceNodeView`,
`PlayAdvancedView`, `PlayKit*` and `NativeGameKits*` are also reached from the L19 run through
`PlayLiveStationPage` (C). A change in those shows in both. A change in `PlayExperienceView` itself does not reach A–D.

Entry points that put a real `topicId` / `activityId` on "play-session": `CheinUI/Sources/L13Orders/TicketViews.swift:1084,1800`
(票夹 开始游戏). `CheinAppRoot` keeps only those two parameters (`L19RootParams.filter`). A link or secondary page goes
`NativeSessionDestination` → `MPParityDestination` → `App/MPReviewedPageScreen.swift:291` → E.

`L19GamesUsage` (`App/CheinUsageLive.swift`) wraps `L19GamesLive`. A new `L19GamesData` member with a protocol default is
silently hidden unless the wrapper forwards it. All new members are forwarded, and `CheinUsageLiveTests` checks it.

## Items

| Item | What the player gets | Mounted screen (letters above) | Result |
|---|---|---|---|
| L11 slots | The accusation asks who + how + why. 指认 waits for every slot, then sends `SUBMIT_ACCUSATION` after 确认指认 | C `NativeGameAccusationKit`; also `PlayKitAccusationView` when the native games flag is off | ported. The launch line's direct-send list only knew `SUBMIT_QA`; without the fix 确认指认 would have opened a second review |
| L11 closeHint | 「很接近了：N 处或更少错误」 after a wrong answer | C sort, match, classify, hangman, accusation | ported; classify draws its own verdict, so the line was added there too |
| L11 remember | 「X会记住这件事」 after a branch choice | C `ChoiceBranchKit` (`ChoiceKits.swift`) | ported |
| L09 answer cost | The server's cost line before answering, its cooldown, and answering closed once the tries are used | C node page; **B plain station** | ported in C; **moved** into B |
| L09 price before 看答案 | The confirmation names the points and 「这一站记 0 分」; a locked answer shows the server's wait text; free directions row; the entry pulses, never opens by itself | C hint panel and kit hint sheet; **B 提示 button** opens the same station page with the ladder | ported; B had no hint and no 看答案 at all, so a choice station with no tries left would have been a dead end |
| L14 | 卷宗, 证言, 街道序列 (round-2 head: a withdrawn witness counts as finished) | C `PlayAdvancedView` sheets | ported. A write that does not settle frees the buttons (the lane version stayed busy) |
| L13 | A character line on arrival and on a wrong answer, a closing line at the end, the companion on the way | **B**, C (wrong answer), **D**, **A** | **moved**. See the grant note below |
| L10 | Authored walking lines and characters' near / long-stay lines | **A** (`PlayLiveWalkLines` over `L19LivePlay`), E | **moved** onto the launch line's own `PlayWalkingSync` + `PlayCorridorCueOverlay`; the lane's second engine was not added |
| L12 rating, grid, endings | 路线评级 S/A/B, 战绩 squares with share, 结局图鉴 | **D** `L19FinishRecordView` | **moved** |
| L12 D8 countdown | 距活动结束 N 分钟 / 本局还可玩 N 分钟, last two hours only | **A** | **moved** |
| R3A scoring version | Runs opened before the switch get no `answerCost`: no cost line, the local cooldown rule stays | B, C | nothing to change, covered by the optional decode |
| R3A accusation cap | 1–2 tries, then the server's 指认错误 ending | C reads `accusation.result` | nothing to change |
| R3A reactive effects | The app sends client moments only and no effects | B, D, A | nothing to change |

### Dropped, with reason

| What | Why |
|---|---|
| L12 `nextRoute` card and 第二条 8 折 | A paid route with a price. v1NoPurchase |
| L12 `TopicSelfPlayFlow` lower-price confirmation | Payment flow, closed in v1 |
| L12 sections in the old finish summary (E) | The finish page players reach is D |
| L10 author page 沿途语音 (`NativeCorridorBeatsAuthorView`) | A new page and entry |
| L10 recorded voice, 「AI 合成」 label, screen kept awake | The launch line has no audio driver in production (`PlatformConsumerSessionOwner`), so lines are text only; the L19 run page has no navigation state to keep the screen on for |
| L10 call-style card | No voice to play in it |
| L13 `kits.json` drift test | The backend's `kits.json` is behind the launch line (sensor report / skip, `SKIP_CLOSED_PREDICT`, barter, mixer, L11 and L14 actions), so the test cannot pass until chengyin updates the file |

## Contract notes

- New request: `POST /api/play/reactive/line` (form: scope, `concept` ARRIVE / IDLE / RUN_END, `channel` npc / finale, `nodeId`).
  Registered in `ChinaReviewedRouteCapability.playRuntimeOwnerGrant` and `ReviewedProductionGateLeases.playPaths`.
  `GET /api/play/companionLine` was already live and is now on `playRuntimeReadPaths`.
- `JourneyContentService` reads are off in Release (`ReleasePlayerServiceAuditTests`). That switch was not touched: the lines
  go through the play service's `.reads` grant instead. An older server (404) means silence.
- Read as optional: `answerCost`, `retryAfterSec`, `triesExhausted`, `data.reactiveLine`, help `tag / lockText / locked /
  freeReason / hintReady / direction`, `accusation.slots / closeHint`, `branch.remember`, corridor beat `nodeId / phase /
  cooldownSec / minAccuracyM / castId / once`, report `rating / shareGrid / endingGallery`, nodes `playUntil / playUntilInGrace`.
- Sent: `SUBMIT_ACCUSATION {suspectId, slots}`, `confirmZeroScore: true` on the ANSWER level, and the three L14 action groups.

## Known gaps

- The backend does not attach `reactiveLine` to a wrong-answer reply yet (chengyin b6a9e3999). The app shows it when it does.
- Walking lines read location only in the foreground and only when it was already allowed; the page never asks.
- Not seen on a device or simulator from this lane: layout, haptics, compass, GPS drift.

## Merging into `ui/batch-r17-1222`

Tried against `71d5f9879` (A and D in). Eight files conflict and every hunk is two independent additions: keep both sides.
`CheinDataL19GamesLive.swift`, `PlayExperienceView.swift` (`PlayLiveStationPage`: `opensHelp:` in the call, then A's
`.environment(\.playRuntimeGap, …)`), `L19GamesData.swift` (one initialiser with all new parameters, this lane's first),
`L19LivePlay.swift`, `L19Model.swift`, `L19GamesTests/Resilience.swift`, `PlayKitQuestoContracts.swift`, `CheinUsageLiveTests.swift`.
In the two last ones, a function or type closes with the line after the hunk, so the first side needs its own closing brace.

## Checks

- `tools/check_test_shards.py`: 0 errors. `tools/check_scaffold.py`: stops at `team.network`, `team.stale` as on the base; with
  that assertion skipped, the later lints report nothing that the base does not.
- `Tests/ContractChecks`: no failure that the base does not have.
- Swift syntax: all changed files parse (tree-sitter). Not compiled here.
- iOS run: see `CI.md` on `ui/batch-r17-1222`. Tests of this lane: core `DeductionChoicesR17Tests`, `PlayKitQuestoContractsTests`,
  `PlayAnswerCostHintV2Tests`, `DeductionKitsTests`, `ReactiveLineTests`, `PlayWalkingLinesTests`, `PlayContentRenderParityTests`,
  `PostGameFinishLoopTests`; appunit `CheinUsageLiveTests` (shard 01), `ReviewedChinaLaunchCompositionTests` (shard 04);
  cheinui `L19ResilienceTests`.
- Generated files are only in the commit `chore: 重新生成` (project file, `Localizable.xcstrings`). Strings come from
  `tools/add_r17_port_b_localizations.py`.
- Run 51134464431 (called round 5 here) on `783728bf5` (contains this branch's `8dc97eac9`). The run failed, with no failing test of this lane:

  | Job | Result | Tests of this lane |
  |---|---|---|
  | core | failed, 2 tests, not B (L23 of lane C, fixed since; `AgePolicy` words, same at the base) | none in the failure list |
  | cheinui | failed, 3 tests, not B (`RoutingTests` owner, fixed in `df1ff1285`; `lanesNeverBuildARawNavigationStack` and `pageScriptKeepsToItsOwnChannelAndReadsNothingPrivate`: test and source same as at the base) | not in the failure list |
  | appunit 04 | failed, 17 tests | `ReviewedChinaLaunchCompositionTests` passed |
  | appunit 01 | cut off at the 3 h job limit after the simulator crashed | `CheinUsageLiveTests` passed (reasoned, see below) |
  | appunit 02, 03 | failed, 14 and 22 tests | none here |

  The App target compiles. For core and cheinui "none in the failure list" is read from the job log; the result artifacts could not be
  downloaded from this session. In appunit 02-04 no failing test is of this lane. Most of the ones not in `docs/questify-2026/TEST-TRIAGE.md`
  or the older triage files are the `ProfileFavorite*` / `ProfileSettingsFavorites*` classes (several report `notConfigured`); this lane
  does not change that code. The base has no finished run to compare with (51090985913 was cancelled).
- `CheinUsageLiveTests` (shard 01): the integrator read that log (`ROUND4-FAILURES.md` on the launch branch): 1431 passed, 1 failed
  (`ProfileFavoriteRemovalCompositionTests`), then the simulator died in `RoamNearbyOwnedStateRecoveryTests`. Test classes run in name
  order (checked in the logs of shards 02, 03, 04), so `CheinUsageLiveTests` ran before that and is not the failure. This session did
  not see the shard 01 log itself.
- One dispatch of the iOS workflow on this branch (run 51108699685) was sent before the note of 16:20 UTC was read. It was cancelled.
