# Native v4 · lane team (branch `native/v4-team`)

Brief: `handoff/NATIVE-V4-BRIEFS.md` § team (on `native/v4-1219`). Prototype: `origin/proto/integrated-1218`
`proto/pages/topic-template/topic.js` and `proto/pages/clubs-b/team.js` (report §§ C-1, C-2 in
`handoff/PROTO-INTEGRATED-1218-REPORT.md`). Mini-program read on `XXsocietyee/chengyin` master `8026a0c9` (read-only).

## Gating
- New flag `CheinFeature.v4Review1219` (`CheinUI/Sources/CheinRoute/CheinFeature.swift`): `true` in Debug, `false` in Release.
  Every new page state, view branch and live provider below is behind it; with the flag off the old views and state lists
  are unchanged (the flag is read at each branch, the new states are appended to the catalogues only when it is on, and the
  two new live providers are registered only when it is on).
- Other v4 lanes may add the same file; it is identical by design — keep one copy when merging.

## How to review (Debug)
CheinHost (offline review host, samples): `--page <id> --state <state>` (add `--en` for English).

| Page (prototype id) | States | What to look at |
|---|---|---|
| `topic-detail` (L17) | `applied`, `prep-done`, `prep-night`, `prep-loading`, `prep-error`, `prep-refused`, `signed-out`, `normal` | 开局前准备 row text per state (正在加载… / 加载失败 · 轻点重试 / 夜间 20:00–06:00 开放 / 还有 n 项未勾选 / 已全部勾选 / 登录并购买后可查看), sheet: 可玩时段 (red 当前未开放 at night), ticks update the row live, 开始游玩 disabled until ready, `prep-refused` → grey 按平台规则，现在不能开始这个主题。; 组队 card: 已组 3 支队伍 / 还差 3 人, rows 开始时间 · 集合点, n/4, 还差 n 人 (hidden on the 4/4 team); bought → row → 队伍详情, 「查看本场全部队伍 ›」 → 我的队伍 · 本场招募; not bought → 购买后可在地图上组队 |
| `my-teams` (L10) | `normal`, `rows-ok`, `rows-wait`, `rows-lead`, `rows-bad`, `recruit`, `recruit-loading`, `recruit-error`, `recruit-empty`, `recruit-guest` | the four counts 已通过 / 审核中 / 带队 / 未通过 are filter tabs (tap again = all); 本场招募 tab (session line, 已加入 · 进入队伍 / 可申请 · 申请加入 → A alert 申请加入这支队伍？ → 已申请 / 申请审核中, note 满员的队伍不列出。申请后队长同意才算加入。; guest → login) |
| `team-detail` (L10) | `running` (leader), `running-member` (new), `ended`, `normal`, `member`, `board-error`, `board-empty` | members with 队长 / 队员 / 我 (+ 不在岗 sample) tags; 队伍进度 matrix node × member with 全队 row (完成 or k/required), 全队已完成 n / 8 个节点, 当前在岗 n 人，每项需 m 人完成 (m = ceil(ratio × 在岗)), legend + key; prototype demo link 林夏 → node 4 (3 → 4 / 8); 本场队伍排名 sorted, out of /8, my team tinted; 退出队伍 / 举报队伍 and grey 退队不退款，退票请到订单 · 去订单 |

Main Debug app (signed in, live providers): `my-teams` opened with `{tab: recruit, ownerType, ownerId}` reads the lobby;
a live `team-detail` (from 我的队伍) shows the member tags, the live 队伍进度 / 排名, 举报队伍 and the refund note.

## Pages / states built
- **topic-detail · 组队** (`L17V4TeamsCard`, `CheinUI/Sources/L17Topics/TopicsV4Team.swift`) — prototype `tdDetailPane` teams.
- **topic-detail · 开局前准备 row + sheet** (`L17V4PrepRow`, `L17PrepSheet.v4Body`, `L17PrepV4`) — prototype `prepRow` /
  `prepSheet`; states `applied`, `prep-done`, `prep-night`, `prep-loading`, `prep-error`, `prep-refused`, `signed-out`
  (prep-* render as the bought page, as in the prototype). Sheet keeps the lane's existing tall presentation.
- **my-teams · status tabs** (`MyTeamsView.statTabs`) — `.mt-stats`; states `rows-ok/wait/lead/bad`.
- **my-teams · 本场招募** (`MyTeamsView.recruitPane`) — states `recruit`, `recruit-loading`, `recruit-error`, `recruit-empty`,
  `recruit-guest`; opened by `{tab: 'recruit'}`. Apply uses the existing A alert (`L10Dialog` → `CheinAlertHost`).
- **team-detail** (`TeamDetailView.v4Board`, `L10TeamMatrixCard`, `L10TeamRankingCard`, `L10MemberTags`, `L10LeaveRefundNote`,
  `CheinUI/Sources/L10Teams/L10V4Team*.swift`) — states `running`, `running-member` (new), `ended`.
- **team-detail live** (`TeamDetailLiveView`): member tags (我 from the board's `mine`), `L10TeamProgressSection`
  (loading / hidden when not applicable / sign-in / error + retry / 暂无节点 / matrix + ranking), 举报队伍 as a B
  confirmationDialog with the mini-program's reasons, refund note.
- Params: `CheinAppRoot` now forwards `tab / ownerType / ownerId / scope` to `L10TeamsRoot` for `my-teams` only (flag on).

## Endpoints used (all existing; no new server writes)
| Feature | Endpoint | Native reader |
|---|---|---|
| 队伍进度 matrix | `GET /api/orient/team/detail {teamId}` → tasks, members (role, doneTaskIds, mine), threshold {ratio, activeCount, required}, summary, team {ownerType, ownerId} | `TeamOrientBoardHTTPAccess.loadBoard` (decode extended additively in `Core/TeamOrientBoard.swift`: `role`, `mine`, `activeCount`, `ratio`, `ownerType`, `ownerID`) → `L10TeamProgressLive` |
| 本场队伍排名 | `GET /api/orient/team/ranking {ownerType, ownerId}` | `TeamOrientBoardHTTPAccess.loadRanking` |
| 本场招募 | `GET /api/orient/team/lobby {ownerType, ownerId}` + `/api/team/my` (已加入) | `OrientSessionService.lobby`, `TeamCoordinator.loadTeams` |
| 申请加入 (lobby) | existing apply (`NearbyTeamCoordinator`, same as the map) | `L10TeamsData.applyToNearbyTeam` |
| 举报队伍 | `POST /api/team/report {teamId, reason}` (MP team-report-sheet) | `TeamOrientBoardAccess.reportTeam` |
| 开局前准备 | `GET /api/play/setup {topicId}` | `PlayTopicSetup.read` → `L17TopicPrepLive` |
| 开始游玩 pre-check | `POST /api/orient/safety/check {topicId}` (ORIENT_DISABLED / ORIENT_NOT_ORIENTEERING do not block, as MP) | `OrientSessionService.safety` |

New provider protocols: `L10TeamProgressData` (`L10V4TeamData.swift`), `L17TopicPrepData` (`TopicsV4Team.swift`);
live classes in `App/CheinDataL10TeamsLive.swift` and `App/CheinDataL17TopicsLive.swift`, registered only with the flag on.

## Missing endpoints / fields
| Method | Path | Fields | Page |
|---|---|---|---|
| GET | `/api/orient/team/detail` | `members[].onDuty` (or `away`) — the prototype's 不在岗 tag; today the server lists only active (not-quit) members and `activeCount` = their count, so live rows never show 不在岗 | team-detail |
| GET | `/api/orient/team/lobby` | `startDate` (and `addressName`) per row — 本场招募 「HH:mm 出发」; live rows show 队长 only | my-teams 本场招募 |
| GET | `/api/orient/team/lobby` (or `/api/team/nearby` with `topicId`) | `startDate`, `addressName`, `activityId` per team for a topic | topic-detail 组队 card live (still sample-only: the live topic page already hid this card before v4; MP builds it from `/api/team/nearby` around the first node, filtered by `topicId`) |

## Not done / follow-ups
- topic-detail 组队 card is not wired live (see table); 「查看本场全部队伍 ›」 therefore opens 本场招募 with samples only.
  Live 本场招募 works when `my-teams` gets `ownerType/ownerId`.
- Lobby 申请加入 reuses the map's apply coordinator; if the coordinator refuses a team it did not list on the map, the page
  shows the generic failure copy. Needs a check on device.
- The `cheinui-compile` workflow does not trigger on PRs into `native/v4-1219` (branch filter `native/launch-*`); it was
  started by `workflow_dispatch` on this branch (green, see Checks). Release was not built (flag-off paths are the old code).
- `CheinUI/Sources/CheinRoute/CheinFeature.swift` also exists on the play / passport / me / event branches with the same
  name and Debug-on / Release-off meaning but slightly different text: an add/add conflict to resolve by keeping one.

## Open questions (owner)
1. Matrix grey note: the prototype names `/api/play/arrive` and `members[].doneTaskIds`; the app shows the same rule without
   API names (「每次扫码到达都会把这个节点记进该成员的已完成。每项需完成人数 = 在岗人数 × 50%，向上取整；不在岗的成员不计入。」). OK?
2. 举报队伍 reasons: prototype sample (队名或头像违规 / 现场骚扰或辱骂 / 冒用他人身份 / 其他) vs the mini-program's
   (广告或营销骚扰 / 色情低俗或违法内容 / 诈骗或虚假信息 / 辱骂或人身攻击 / 其他问题). Live uses the mini-program list (it is
   what the server receives); the Debug sample sheet keeps the prototype list. Which list wins?
3. Report §C open questions 2 and 6 still apply: ratio 50% (server `teamCompletionRatio`), 不在岗 not counted; each team row
   opens 队伍详情 (mini-program: the whole card opens 本场招募); keep the signed-out 开局前准备 row?

## Mini-program issues found
- None blocking. Note only: `subpackageRoam/my-teams` lobby rows show no start time because `/api/orient/team/lobby` has none
  (same gap as above), while the prototype shows 「19:30 出发」.

## Checks
- `python3 Tests/ContractChecks/check_no_nested_navigation_stack.py` — ok.
- Contract ratchet (`tools/ci/contract_ratchet.py`, run locally): 308 failing — the same set as `native/v4-1219` (ratchet 309).
- `cheinui-compile` (Debug app build, iOS Simulator) via `workflow_dispatch` on `native/v4-team`: **BUILD SUCCEEDED** —
  https://github.com/XXsocietyee/chein-app/actions/runs/50499878881
