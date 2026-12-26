# QA-1226: retest scripts for the serious repairs of batch 32 and 33

Branch `qa/1226-retest-scripts`, cut from `ui/batch-1222-b32` at `915faa21f`. Scripts only: no app code changed.

**No flow has run on a device or simulator.** They were written from the Swift source and checked only as described in
"Checks" below. The first run will find selector problems that reading the source cannot.

## Refresh on batch 34 (2026-12-26, `c2c59fb381`)

- These scripts are already in batch 34 (merge of #1365). This refresh changes one flow and this report.
- **Repaired since:** QA-520 doubt 1. The countdown starts on the first tap (`29ec538941`, #1454). The flow used to
  confirm a review sheet there, which would now hide the fault if it came back, so that step is removed: a sheet is a
  FAIL.
- **QA-523 is in the batch** (`8e1cf0602`, #1465); a build of batch 34 is enough, no build of PR #1310 is needed.
- **QA-520 Part B cannot open its stops by itself.** `play-session` is the native live page. Its rows all carry the same
  id `play.live.station` (`CheinUI/Sources/L19Games/L19LivePlay.swift:204`), and `playx.node.<id>` exists only on the old
  play page. The first wait of each block will fail: open the stop by hand, as "For the tester" says. A per-stop id on
  that row would let the flow run alone. Part A is not affected.
- **Still open** (read again in the code): the other doubts below.
- `check_flows.py`: 7 files, 0 problems.

## The flows

All in `e2e/maestro/qa-1226/` (beside the signed-in journey flows; `run_all.sh` lists its flows by name, so it does not
pick these up). Every flow keeps the app state (`clearState: false`), never signs in or out, and passes the TEST host
with `--e2e-test-host ${TEST_HOST}`. Data ids are variables; pass them with `maestro test -e NAME=value`.

| Repair | Flow | Variables | Writes (last one marked `LAST WRITE` in the file) |
|---|---|---|---|
| QA-515 (PR #1302) | `qa-515-theme-draft-first-save.yaml` | `TEST_HOST` `DRAFT_ID` `TITLE_1` `TITLE_2` | 2: 保存草稿 after app start 1, 保存草稿 after app start 2 |
| QA-520 (PR #1305) | `qa-520-game-start-button.yaml` + `subflows/qa-520-one-kind.yaml` | `TEST_HOST` `ACTIVITY_ID` `NODE_REACTION` `NODE_COUNTDOWN` `NODE_STOPWATCH` `NODE_TYPEIN` `NODE_BALLSHAKE` `NODE_QUIETHOLD` `NODE_COMPASS` `NODE_SHOUT` | 1 START_CHALLENGE per kind (quietHold / shout also send their result); last: shout |
| QA-521 (PR #1306) | `qa-521-full-event-waitlist.yaml` | `TEST_HOST` `EVENT_ID` | 2: 加入候补, 退出候补 |
| QA-523 (PR #1310) | `qa-523-refused-chat-message.yaml` + `subflows/qa-523-one-chat.yaml` | `TEST_HOST` `REFUSED_TEXT` `OK_TEXT` `ROOM_CONV_ID` `CLUB_CONV_ID` `TEAM_CONV_ID` `TEAM_ID` `GAME_TEAM_CONV_ID` | 2 per chat (refused send, next send); last: the in-game chat's next send |

Shared: `subflows/consent-if-shown.yaml` (taps 同意 on the usage-consent sheet only if it shows) and `check_flows.py`.
Each flow's header says what must exist before, which taps write, PASS / FAIL, and what it leaves behind.

Pages are opened with the DEBUG launch argument `--open-page <pageId>?<params>` (`App/AppSession+DeepLink.swift:67`,
`handoff/QA-DEBUG-ENTRIES.md`). It is consumed once per process, so a second open in the same run uses the DEBUG link
`chein://page/<pageId>?…` (`App/NativeSessionLinkIntake.swift:20`):

| Flow | Page opened |
|---|---|
| QA-515 | `project-edit?topicId=${DRAFT_ID}`, then `my-projects` |
| QA-520 | design fixture `shots-game-compass`, then `play-session?activityId=${ACTIVITY_ID}` |
| QA-521 | `activity-detail?id=${EVENT_ID}` |
| QA-523 | `channel-chat?conversation=…&kind=group` (room, club), `…&team=…` (team), `…&kind=team` (in-game) |

QA-523 was not on `ui/batch-1222-b32`. It is in batch 34 (#1465).

## Checks that were run, and their real result

1. **YAML parse**: `python3 -I e2e/maestro/qa-1226/check_flows.py pr1310` parses every file with PyYAML 6.0.3
   (`safe_load_all`), checks that each one is a config document plus a command list, and that every `runFlow` file exists.
   Result: 7 files, all parse, every subflow found.
2. **Ids and texts in the source**: the same script takes every `id:` and every text selector of `tapOn`,
   `assertVisible`, `assertNotVisible`, `extendedWaitUntil` and `below`, plus the ids and game kinds handed to subflows
   in `runFlow env` (`START_ID`, `AFTER_ID`, `KIND`), and looks each up with `git grep -F` in `*.swift`, `*.xcstrings`
   and `*.txt` of `HEAD`, then of the given ref (`pr1310` = `refs/pull/1310/head`). Regex texts are reduced to their
   longest literal part. Ids with a `${VAR}` part are looked up by their fixed prefix (`playkit.open.`,
   `playkit.screen.`, `playx.node.`), and `playkit.sensor.compass` as the built id `"playkit.sensor." + kind.rawValue`.
   Game kinds are checked against the cases of `PlayKitScreenKind`. Texts that are only a variable are skipped as test
   data. **Result: 0 problems**, all ids and texts found on `HEAD` (the text 发送失败，点此重试 is a visible line only in
   the PR #1310 room layout (`ChatDiscord.swift:585`); on HEAD it is also an accessibility label). A control run on a
   made-up id and text reported both as MISS, so the lookup does fail when it should.
3. **Page ids and launch arguments** (checked by hand with `git grep`): `project-edit`, `my-projects`,
   `play-session`, `activity-detail`, `channel-chat`, `shots-game-compass`, `--open-page`, `--design-fixture` and
   `--e2e-test-host` all occur in the Swift source.

What the checks do not show: that a text is drawn on that page at that moment, that a selector matches only one
element, that a page opened by `--open-page` is the one the flow then expects, and anything about timing.

## Identifiers missing: visible text used instead

| Where | Control | Used instead |
|---|---|---|
| `CheinUI/Sources/L18Publish/TopicEditorScreen.swift:653,665` | theme name field | its accessibility label 主题名称 |
| `TopicEditorScreen.swift:547,551,4160` | toolbar 更多, 完成; menu item 保存草稿 | the visible texts |
| `App/PlayExperienceView.swift:2534` | NavigationLink 特殊玩法 (`playx.advanced`) | the visible text |
| `CheinUI/Sources/L06Messages/ChatView.swift:1729,1770` | chat composer field, 发送 button | placeholder `发消息.*`, label `^发送$` |
| `ChatView.swift:774` / `ChatDiscord.swift:578` | the not-sent mark | its label / line 发送失败，点此重试 |
| the chat's failed-row menu (`ChatLive.swift:404`) | 删除 | the visible text |
| `App/RegistrationSheetView.swift:597` (`CheinAlertHost`) | the 退出候补队列? alert and its 退出候补 button | the text, taken `below` the alert's message so the form's own 退出候补 button is not hit |
| the system back button of the sign-up form | 返回 | `nav.back` when the page draws its own, else the text 返回 |

## What no script can prove

- **QA-515**: that what the page does not show (stop settings, hidden values) survives a save. The flow changes and
  checks the theme name only. The bug class of the repair (rows re-keyed after a restart, server defaults over hidden
  fields) needs the stored draft read back field by field, which only the server side or a unit test can do (the PR adds
  `Tests/AppUnitTests/L18TopicSendLiveTests.swift`). The my-projects check reads the server's name, not the stops.
- **QA-515**: that the reopened name comes from the server. The editor restores this device's page copy
  (`_l18TopicPage`), so a reopen can show the name even if the server lost it. Only step 11 (my-projects) reads the
  server's own list.
- **QA-520**: on a simulator the sensor kits (compass, ballShake, quietHold, shout) have no sensor: their button shows
  but stays greyed (`enabled && active && stage.supported`), so "one tap starts it" can only be shown on a real phone.
  The flow pictures the greyed button and does not tap it.
- **QA-520**: reaction and compass change no identifier when they start; PASS is read from picture 02 (the reaction
  stage leaves 点一下开始; the compass 开始 disappears).
- **QA-521**: an offered place (确认名额) and its expiry need the server to hand a place to this account; the flow
  never confirms a place, signs up or pays, and does not cover them.
- **QA-523**: which code the server answers a refusal with. The repair only changes the 500 / 409 / 429 case (refused,
  read back by `api/im/send-receipt`); a 400 / 403 refusal worked before. The page looks the same either way. Ask the
  server side which code `${REFUSED_TEXT}` gets, or the flow may pass without touching the repaired path.
- **QA-523**: the English page never shows the server's sentence (only a short Chinese one is shown, `refusal(_:)`).
  The flows run in Chinese.
- Anything about timing (slow answers, a send that times out), offline, and a second account.

## Doubts about the repairs (states next to the repaired one)

### QA-515 theme draft first save

1. The row map (page row id → stored key) is kept only in this phone's page copy (`_l18TopicPageRows`). A draft opened
   on another phone, after a reinstall, or after the local copy is gone falls back to matching by order. When counts or
   order disagree, `l18Settled` returns nil, `l18Compose` returns nil and the save ends in 未成功，请重试. The edit is then
   no longer lost, but it can't be saved either, with no way out on that page. Not covered by any flow (it needs two
   phones or a cleared app, both ruled out here).
2. A pass route without its owned club saves on the phone only (已保存到本机). The flow counts 已保存到本机 as FAIL, so use
   a draft that can be saved to the cloud.
3. 完成 with changes saves and leaves at once (`saveDraft(thenLeave: true)`), and in that case no 已保存到… line is
   shown. The flow uses 更多 › 保存草稿 so the place can be seen, then 完成 only leaves.

### QA-520 game start button

1. **Repaired by `29ec538941` (#1454).** Before that: **countdown needs two taps**: `START_CHALLENGE` of countdown is not a direct write (`directWriteKinds` and
   `directActions` in `NativeGameScreenHost.swift:25,32` do not name it), so 开始 opens the review sheet and 提交
   (`playkit.review.confirm`) starts the run. The other seven kinds start on one tap. If "one tap" is the rule, countdown
   still breaks it; the flow confirms the sheet and pictures it (`qa520-countdown-02a-review-sheet`).
2. The five other child kits (jigsaw, scratchCard, compare, barter, mixer) still publish their bottom button from
   inside a list section (`.onChange(of: publishKey, initial: true)` on a `Group` of `Section`s). Each of them always has
   a first row today, so the fault doesn't show, but it is the same structure the repair removed for the timed and
   sensor kits. Not covered (they are outside this repair).
3. reaction has no bottom button before a result: its start is the stage itself (`playkit.reaction.target`), as in the
   mini-program. The repair fixed its clock (the `.task(id: ticker)` that hung on the empty first section).

### QA-521 waitlist

1. The waitlist is offered only when the page's own action is 报名 or 暂无可报名票种, and only for the tickets that
   `ReleaseCommerce.selectableTickets(…, paymentOpen:)` returns. With payment off a paid ticket is not in that list, so
   **a full paid ticket with a waitlist still can't be reached** from the event page (it keeps 暂无可报名票种 or
   暂不可购票). Use free tickets for this flow.
2. A player queued on full ticket A while ticket B has places sees 报名, not 查看候补 (`return action == noneSelectable ?
   found : nil`; only a held place, 确认名额, goes first). Intentional per the comment, but that player's queue is then
   only on the sign-up form.
3. When the waitlist status can't be read, the page keeps 暂无可报名票种 with no hint, and only a pull asks again.
4. Official events (`official-detail`) are not touched by the repair.

### QA-523 refused chat message

1. The channel-host conversations (`AppSession.channelHostExpandedCoordinator`) keep a recovery journal, and
   `IMExpandedCoordinator.settleRefusal` returns nil for an owner with a journal (`guard recovery == nil`). A refused
   picture or route card there still ends as 结果未确认 and can hold that chat. Not covered: there is no page id that
   opens that path directly.
2. The text path (`MessageActionCoordinator.settleRefusal`) reads the receipt without checking that the receipt route is
   switched on (the IM path checks `canReadSent`). Without `api/im/send-receipt`, a 500 / 409 / 429 refusal stays
   结果未确认 as before.
3. The chats that use `MessagingHistoryView` (the older club chat `SessionClubChatView`, the MP page screens, the merchant
   inbox) get the core repair but show no reason. Not covered: today's club page opens `channel-chat` (`ClubDetail.swift:216`).
4. The app's own in-game channel (`App/SessionInGameChannels.swift`) has no backend route and hides its entry. "In-game
   chat" in the flow is the team chat of a game as `U3GameChannelEntry.swift:15` opens it (`channel-chat … kind=team`).

## QA-520 by game kind: where the start button is published

Before the repair, all eight hung their modifiers, including `.onChange(of: submitKey, initial: true) { publish(primaryAction) }`,
on their first list section, and the timed kits also hung their clock there. A section with no row (no `kicker` line;
for the timed kits, reaction, countdown and an uncapped type-in have no config row) never appeared, so nothing published.
Now `PlayKitScreen.nativeGameHost` wraps the whole `NativeGameShell` in the kit (`container:`), and the modifiers hang
on the screen. The shell's bottom button is `nativeBottomAction` → `nativeChildSubmit`, shown only while
`model.isCurrent && raw.object != nil` and the stop has no terminal result (`NativeGameScreenHost.swift:243`).

| Kind | Published where (after the repair) | Start control and condition | Covered by |
|---|---|---|---|
| reaction | `NativeGameTimedKit.body` on the container; `primaryAction` is nil until a result | the stage `playkit.reaction.target` (点一下开始), enabled while `enabled` and the phase isn't measured; one tap = START_CHALLENGE, direct | Part B block 1 (picture 02 judged) |
| countdown | `NativeGameTimedKit.body` → bottom button | `playkit.challenge.start` 开始 in phase idle / interrupted, enabled `enabled && validConfiguration`; START_CHALLENGE, direct since #1454 | Part B block 2 |
| stopwatch | `NativeGameTimedKit.body` → bottom button | `playkit.challenge.start` 开始 (or `nativeGames.stopwatch.again` 再来一局 after a miss with chances left), same condition; direct | Part B block 3 |
| typeIn | `NativeGameTimedKit.body` → bottom button | `playkit.challenge.start` 开始 in idle; none once passed (已完成, disabled); direct | Part B block 4 |
| ballShake | `NativeGameSensorKit.body` → bottom button; one shake = 开始 too (`cyOnShake` on the container) | `playkit.sensor.calibrate` 开始 / 免费重试 (team challenge), enabled `enabled && active && stage.supported && !challengeClosed`; none when skipped | Part B block 5 (greyed on a simulator) |
| compass | `NativeGameSensorKit.body` → bottom button | `playkit.sensor.calibrate` 开始, enabled `enabled && active && stage.supported`; none when `done` or skipped | Part A (fixture, shown) + Part B block 6 (greyed on a simulator) |
| quietHold | `NativeGameSensorKit.body` → bottom button | `playkit.sensor.calibrate` 开始 in idle / interrupted / measured, enabled `enabled && active && stage.supported`; then listens and starts / submits by itself | Part B block 7 (greyed if no microphone) |
| shout | as quietHold | as quietHold | Part B block 8, the LAST WRITE (greyed if no microphone) |

## For the tester

- Fill the variables with ids from the TEST server; none are in this repository on purpose.
- Pictures land where Maestro puts them (`--test-output-dir`); their names start with the repair (`qa515-…`).
- The QA-520 live part assumes the play page reached by `play-session?activityId=…` lists its stops as
  `playx.node.<id>` (`App/PlayExperienceView.swift:617`). If that page shows the newer live list instead
  (`play.live.*`), the first wait fails with a picture: note "path blocked" and open the stop by hand.
