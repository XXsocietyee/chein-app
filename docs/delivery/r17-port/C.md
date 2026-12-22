STATUS: in progress - mount table done, porting

# r17 port, lane C (L18, L22, L23, L16, L17, L21, L24, L27)

Branch `ui/r17-port-C`, cut from `ef699b748`. Sources: `feat/r17-L16/17/18/21/22/23/24/27` at their current heads; contracts from chengyin `b6a9e3999`.

## How a player reaches the play code

| Name | Path from the app root |
|---|---|
| **P1 run page** (normal) | `App/QuestifyApp.swift` `NativeSessionRoot` → `CheinAppRoot` → `CheinLane.games` page `play-session` (票夹 开始游戏 `L13Orders/TicketViews.swift:1084,1800`, params `topicId`/`activityId`) → `L19Root` → `L19LivePlay`, data `App/CheinDataL19GamesLive.swift` |
| **P2 station page** (normal) | P1 → a story station with a playkit / photo / preference task (`needsStationPage`) → `L19LiveKitSheet` → `L19GamesLive.l19StationPage` → `PlayLiveStationPage` (`App/PlayExperienceView.swift`) → `PlayExperienceNodeView` → `PlayAdvancedView` → `PlayKitScreen` → `NativeGameShell` |
| **P3 finish page** (normal) | P1 → completed / ended → `L19LivePlayGate` → `L19FinishRecordView`, data `App/CheinDataL19FinishLive.swift` |
| **P4 old play page** (door code only) | L02 `scan-entry` (`App/CheinDataL02DiscoverSocialLive.swift:398`), `NativeSessionLinkIntake`, or `NativeSessionDestination` `PlayerCodeEntry` → `NativeEntryLandingView` `.activityPlay` / `.topicSelfPlay` → `SessionPlayRuntimeView` → `PlayExperienceView` |

Correction to the brief: `PlayKit*` and `NativeGameKits*` are **not** only behind `SessionPlayRuntimeView`. P2 mounts them from the normal run page, so a playkit change there reaches players. `PlayExperienceView` itself (map, HUD, tools menu, punch sheet, team backpack) is P4 only.

## Plan per item

| Item | What the player gets | Mounted screen (path) | Result |
|---|---|---|---|
| L18 shared hint cooldown | 全队冷却 N 秒 counts down in the team hint sheet | sheet was only in P4's team backpack | **moved**: team hint rows added to P2; the sheet itself is ported, so P4 has it too |
| L18 keepGoing answer | an intermediate answer is neutral, no red, no error haptic | P2 (`NativeGameShell`, `PlayKitQuestionForms`) | **ported** |
| L18 flawless clear | 零提示 · 全站满分 on the result | P3 | **moved** (was `JourneySettleView`) |
| L22 feedback loop | 遇到问题: five choices, sent with the run id | P1 (one row on the run page, system dialog; no new page) | **moved** |
| L22 analytics keys | same event names and per-occurrence keys as the mini program | P1 through `L19GamesUsage` | **moved**; only events the app really sends are allow-listed |
| L23 timed stations | a timed station reads the server at its deadline until the end state; countdown on the server clock | P2 (`PlayAdvancedView`) | **ported** |
| L23 safe messages, unknown result, stale location | no English infrastructure text; 确认中 wording; no frozen distance | P1/P2 messages, `poi-challenge` (`CheinDataL20PlayLive`), location observer | **ported / moved** |
| L16 seasonal layer | festival narration strip on the run | P1, P3 | **moved** |
| L16 daily city lesson | question, result, weekly streak, festival days | `CheinLane.passport` page `tools-goals` (护照 → 探索目标), a section, no new page (same decision as the mini program round 2) | **moved** |
| L16 author funnel | per-stop reached / passed / hints / drop | `CheinLane.topics` page `my-projects`, project card menu → existing sheet host | **moved** |
| L16 heads-up safety | walking reminder once; over 25 km/h arrival pauses and asks 你是乘客吗 | P1 | **moved** |
| L16 targeted offline cache | the last read of a route opens read-only offline (3 newest) | P1 | **moved** (Core ported, L19 shows it) |
| L16 progress clock | route progress clocks as small rings | P1 | **moved** |
| L16 report a problem | same row as L22 | P1 | **moved**, no support ticket: see gaps |
| L17 | difficulty (topic-detail), about-distance left (P1), no scan wording where there are no codes (P1), badge wall from the result (P3) | `topic-detail`, P1, P3 | **moved**; 城市路线目录 not ported |
| L17 empty wallet → routes | already there: `ticket-wallet` empty → 去发现 → home | `L13Orders/TicketViews.swift:602` | **nothing to do** |
| L21 offline copy, option thumbnails | text copy when no route copy exists; smaller option pictures | P1, P2 | **moved / ported** |
| L24 social proof | ratings only from 3 reviews up | `topic-detail` | to check |
| L24 pass saving line, from-price value line, gift resend | prices to pay, a tagline, a closed gift flow | — | **dropped** (rules 2 and 3) |
| L27 | privacy manifest, purpose string, data catalogue | `Resources/PrivacyInfo.xcprivacy`, `docs/ops-safety/client-data-catalog.json` | **ported**, limited to what is really collected |
