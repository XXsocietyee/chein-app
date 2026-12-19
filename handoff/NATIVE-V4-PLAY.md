# Native v4 · play lane (12-19)

Brief: `handoff/NATIVE-V4-BRIEFS.md` § play. Branch `native/v4-play` from `origin/native/v4-1219`; draft PR into `native/v4-1219`.
Gate: everything new is behind `CheinFeature.v4Review1219` (`CheinUI/Sources/CheinRoute/CheinFeature.swift`): ON in Debug, OFF in
Release. The other v4 lanes may add the same file; if two copies collide on merge, keep one (they are identical in intent).

## Pages / states built

| Prototype page (proto/integrated-1218) | Native | States / pop-ups |
| --- | --- | --- |
| `play-session` 更多 pill + tools sheet (`zzz-1219c-play-menu.js`) | L19Games `L19V4Tools.swift` (`L19V4PlayOverlay`, `L19V4Tools`) mounted on play-session in `L19Root.swift` (local game and live run) | review states `menu`, `menu-free`, `contact`, `holding` (open the tools sheet) |
| 联系主办 / 联系商家 | first group of the tools sheet + grey note 拨号不代表已接听或救援已受理；不上传你的位置。 | A alert 拨打「…」的电话？ (`L19DialogKind.callContact`) → system call via `tel:` only after 拨打 |
| 同路的人 → 同行者榜 | `L19V4Board` (C) | rank, n 关 · time, 打个招呼 (→ im-chat), my row, empty 这一场还没人上榜…, rule line; state `board` (`board-empty` stays on the existing audit overlay) |
| 暂停这一局 | `L19V4HoldRow` | tap (< 180 ms) pause / resume; hold 3 s red fill 还有 n 站未完成 · 松开取消 → ends → `play-recap`; VoiceOver actions for both; state `holding` (bar half filled) |
| 队伍位置 n/m | `L19V4TeamPositions` (D) | dark map (`gameplay/map-9914601-dark.jpg`) with stops + member dots, chip 实时 · 每 15 秒更新 (re-reads every 15 s live), member list 队长/队员/我 + 已到/在路上, consent note, 完成; state `team-pos` |
| 自动记录足迹 / 到点提醒 / 入场码 / 旅程手记 / 切换章节 / 扫码到达 | tools sheet rows in the mini-program order; free explore keeps 联系商家, 入场码, 旅程手记, 自动记录足迹, 到点提醒 | live run: 入场码 → ticket-wallet, 旅程手记 → journey-report, 扫码到达 → play-scan |
| Station card | `L19V4Station` (C), opened after a solved stop | 第 n 站 · 已完成, story, ✓ result, 去<下一站> › (last: 去看本局结果 ›); state `station` |
| 队伍广播 (`zz-team-broadcast.js`) | `L19V4Broadcast` (D) | 发给 我的队伍 / 本场全部 (10-minute lock), 50-char counter, quick phrases, 本场还能发 / 会收到, rules, 发送 → sent view (已发出 · 会收到 · 这次没发 · 本场还能发 + quote, 完成); state `broadcast` |
| Pinned broadcast | `L19V4PlayOverlay` banner (广播 · from · text · 回一句) | state `team-broadcast`; live: `team-progress.broadcast` |
| 队员广播已关闭 | greyed row + `L19V4BroadcastOffSheet` (C) | state `broadcast-off` |
| `club-director` 商家 (`club-director.js` R2-3) | L09ClubOffice `DirectorV4.swift` (`L09DirV4Rounds` under the console head) | 商家 D: 已招站点 / 待处理申请 / 还没人接, 站点 rows (已承接 / 已邀请 / 邀请商家), 收到的申请 确认, 定向邀请 log (已邀请 撤回 → A alert 撤回协作邀约？, 已接受, 已拒绝 再邀别人, 已过期 再邀一次, 已撤回), contact note, dock 邀请商家 + 招商截止 |
| 邀请商家 | `L09DirInviteSheet` (D stacked on 商家) | ① 选商家 (search, 招商码 / 发给好友, partner / already-invited disabled, empty 附近暂时没有可以邀约的商家) → ② 选站点 (only open stops) → ③ 邀约承接 (terms read-only, 有效期) → 发出邀约 / 正在发出… → new 已邀请 row; started from a stop row the stop is preset |
| club-director 更多 → 现场 → 允许队员广播 | `L09DirMoreSheet` (D) | toggles 开放商家承接 / 允许队员广播 / 置顶 / 只对成员可见 (local only) |
| `club-live-board` 队伍与答题 (new page) | L09ClubOffice `LiveBoardScreen.swift`, registered in `Catalog.swift` only under the flag | `normal`, `map`, `answers`, `member`, `ended`, `loading`, `empty`, `error`, `no-permission`; 队伍 (filters 全部/未出发/进行中/已到站/完成, team cards, 7-segment progress, members + 队伍进度 matrix with 全队已完成 n / 7 and 当前在岗 n 人，每项需 m 人完成, m = ceil(0.5 × on-duty)), 地图 (dark map, team markers, team chips, selected card, privacy note; ended = locked), 答题 (stop chips, question + answer, 已答/答对/答错/未到, per team per member, 第 n 次), member D sheet (status + location, matrix, 答题记录) |

Entry points in the Debug app: play-session 更多 pill (both the embedded game and the live run); club-detail 管理 → 活动导演台 →
`club-director` (in the signed-in Debug app the console now opens as the review sample instead of 此功能暂不可用) → 商家 / 队伍与答题 / 更多.

## Endpoints used (live, `App/CheinDataL19PlayToolsLive.swift`, registered only under the flag)

- GET `api/play/contact` `{activityId}` | `{topicId, nodeId?}` → `{kind, name, phone}` (`PlayContact.read`) — 联系主办 / 联系商家.
- GET `api/play/leaderboard` → `{list[], me}` (`PlayExperienceCoordinator.readLeaderboard`) — 同行者榜 (no time: the legacy board has
  `elapsedSeconds` but Core's row does not keep it).
- GET `api/club/lead/team-progress` `{activityId}` → `arrived`, `total`, `members[] {memberId, nickname, done, arrived, isLeader}`, `broadcast`
  (`loadLead`) — 队伍位置 list and the pinned 广播.
- POST `api/club/lead/broadcast` `{activityId, text}` — leaders only (`performLead(.broadcast)`); players see 现在只有队长能发队伍广播。

## Missing endpoints (sample in Debug only, nothing written to the server)

| Method · path (proposed) | Fields | Page |
| --- | --- | --- |
| POST `api/play/team-broadcast` | `{activityId, scope: TEAM\|SESSION, text ≤ 50}` → `{reached, notReached, left}`; limits 5 / player / session, SESSION once per 10 min, content check | play-session 队伍广播 (player) |
| GET `api/play/team-broadcast/latest` (or add `from` + `broadcastAt` to team-progress) | `{text, fromName, teamName, at}` | pinned 广播 banner (from line) |
| GET `api/club/lead/team-positions` | `{activityId}` → `members[] {memberId, lat, lng, updatedAt, shared}` only for consented members while running | 队伍位置 map dots; club-live-board 地图 |
| POST `api/club/topic-setting/player-broadcast` | `{topicId|activityId, enabled}` + read field `playerBroadcastEnabled` | club-director 更多 → 允许队员广播; play-session `broadcast-off` |
| GET `api/game/session/answers` | `{activityId, nodeId?, memberId?}` → `rows[] {teamId, memberId, nodeId, answer, correct, tries, at, kind: TEXT\|PHOTO\|FREE}` (host + station partner only) | club-live-board 答题 + member sheet |
| — (exists, not wired) GET `api/game/session/view?perspective=CLUB` | `teams[] {teamId, teamName, completedNodes, totalNodes, status, members[]}` | club-live-board 队伍 (`L09LiveBoardData` declared, no app implementation yet) |
| — (exist, not wired) POST `api/project/home`, `api/merchant/chapter-application/{invitable, invite, invite/revoke, owner-list, audit}` | see brief research | club-director 商家 / 邀请商家 (`L09DirectorRecruitData` declared; the whole console is still sample-only, as before this lane) |

Pause / end in the live run: the tap / hold row only toggles the local clock and opens `play-recap`; the server keeps the run via
`api/play/run-session/save|clear` through the old play screen's coordinator (`pauseRun` / `endRun`), not wired from L19 yet.

## Mini-program issues found (not edited)

- `pages/play/index.wxml` ~475–479: the 队伍位置 row is bound to `leadBroadcastFromTools` — tapping 队伍位置 opens the 队长广播 input, and
  it shows for every member; `leadBroadcast()` does not require the leader, so members can type and get 只有队长可以广播 back.
- `lead.broadcast` is stored but never rendered: the broadcast is only a one-time toast (same text again is not shown; it toasts again after
  a reload); `broadcastAt` ignored; the modal has no 200-char limit while the server cuts silently.
- 同路的人 promises 打个招呼 but the board has no greeting action; `play-board-view.project` drops `elapsedSeconds` / `reachedEnding`.
- Node card `+{{sheet.node.points}} 分` falls back to `n.xp || 12` (index.js ~5419): a node without a score shows +12.
- `host-layers.js _loadShops` sends no latitude / longitude to `/invitable`, so 附近商家 is not distance-ordered and never shows a distance.
- Coop status 3 is labelled 已取消 (not 撤回) and 4 已顶替 exists; the xcx treats 1 (已接受) as terminal but `/api/coop/handle` allows 1 → 3.
- `/api/play/contact` with `activityId` always returns the hosting club (nodeId ignored), so free explore inside an activity never gets 联系商家.
- Director `BROADCAST` deliveries (game-session command) have no reader in `pages/play`.

## Checks

- `python3 tools/ci/contract_ratchet.py 309`: 308 failing before and after (no new failure; same list).
- `Tests/ContractChecks/check_no_nested_navigation_stack.py`: ok. `tools/check_design_lint.py`, `tools/check_a11y.py`: pass.
- Swift compile: Linux cannot compile; the `cheinui-compile` workflow is dispatched on `native/v4-play` (its pull_request trigger only
  covers `native/launch-*`). See the PR for the run.
- `CheinUI/Tests/L09ClubOfficeTests/Contract.swift`: page list expects `club-live-board` when the flag is on.

## Open questions

1. Player broadcast, positions, 允许队员广播, per-member answers: all need backend work (table above) — confirm the limits (50 chars, 5 per
   session, 本场全部 every 10 min) and the 50 % team rule before the server is built.
2. 联系主办: the prototype's call sheet shows the number; natively the A alert dials and iOS shows its own call prompt with the number. OK?
3. The 更多 pill sits bottom-left over the embedded game and may cover game UI on small phones; the live run has no other 更多.
4. Live pause / hold-to-end are local only until L19 is wired to the coordinator's run clock.
