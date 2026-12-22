# ui-1 lanes, fourth set: live data, system features, neutral greys, chapter page

Read `BRIEF.md` first: its steps and rules apply here too. Changes for this set:
- Native only, except `play-chapter`. No `proto/dist` in any commit.
- Titles start with `[WIP]`, the PR body says `WIP`. EVERY commit message carries `[skip ci]`, code too: Macs are short and a push would start one. The build lead compiles many PRs in one batch.
- Several lanes build on open draft PRs. Fetch the branch you build on again before you push, never force-push, and write the merge order at the top of your PR.
- Live data only: a value the server does not send is left out. Never show a sample in a release build.

## live-team: real data for the team panel (#660)

Branch `ui/new-ui1-live-team` from `origin/ui/new-ui1-team-panel`. The panel is `L19TeamPanelInfo` in `CheinUI/Sources/L19Games/L19TeamPanel.swift`; without samples it shows only hold to end.

- Find what the app already reads for a running play session: team, members, the director's contact, the shop's number, the ranking, and team broadcast (rules: 50 characters, 5 per player and session, whole session once per 10 minutes, the director can switch it off). Start with `L19GamesData.swift`, `App/CheinDataL19GamesLive.swift`, the team clients in `Core/`, and the older team screens in `App/`.
- Add one live provider, following how the other `CheinData` providers are registered. Each field is optional and fails alone: no ranking must not hide the members.
- Positions: owner decision, only own teammates, about 500 m coarse, 30 minutes at most, started by the player. The server part is an unfinished draft. Do not build a second way: if the app has no such client yet, show the members without distance and leave a clear optional field.
- Sending: one at a time, the same idempotency key on a retry, the server's refusal in its own words. Nobody outside the team sees anything.
- Refresh when the sheet opens and when a message arrives; no timer shorter than what the app uses today. Stop when the game closes. Clear at sign-out and account change.
- Tests for the mapping, for missing fields, and for the limits.

## live-report: real data for the run report (#661)

Branch `ui/new-ui1-live-report` from `origin/ui/new-ui1-run-report`. Today `L05Entry.resolve` sends a hosted `journey-report` to `missing-param`, and the live report is still `App/JourneyReportViews.swift`.

- Make the new `JourneyReportPage` the live page: register a provider that reads what the old view reads (same `Core` clients), map every field, then route `journey-report` to it. Do not delete the old view; say in the PR what still opens it.
- `JourneyReportRoute`: stops with coordinates, photos, the saved track, the walked distance from the server, times from the memory timeline through `timed(by:)`. Order for the line: saved track, else a walking route between the stops, else stops only. No coordinates: no map.
- `JourneyReportExtras`: own choices from the player's own `PlayRouteState.decisionLog` plus stop names (never a teammate's log), and one nearby route from `ProductionPlayFinishRouteReader` + `PlayFinishRouteCard.pick` when `finishNearbyRoute` is on.
- Each part loads alone. The title and the three numbers come first and never wait for the map. In progress, legacy, error, signed out and missing keep their states.
- A run of another account never opens. Tests for the mapping, the order of the line, and the states.

## live-activity: one Live Activity per run

Branch `ui/new-ui1-live-activity` from `origin/fix/widget-signout-clear-1222` (#666, which ends the cards when the account changes; do not repeat that part).

- Files: `Core/QuestLiveActivityContent.swift`, `Core/QuestLiveActivityMapping.swift`, `App/QuestLiveActivityCenter.swift`, `LiveActivityWidget/QuestLiveActivityWidget.swift`, and `Tests/AppUnitTests/QuestLiveActivity*Tests.swift`.
- While a run is active there is exactly ONE activity. No second team or plan activity starts during a run; one that is already there ends when the run starts.
- Content: optional `teamArrived` / `teamSize`, shown as 队伍 n/4 only when both are known. Compact leading: stop n/m. Minimal: the timer. Expanded: at most ONE button (打卡 after arrival, otherwise none). Old stored content without the new fields must still decode.
- After the run ends the final card stays 20 minutes: `.after(now + 20 min)`. After 7.5 hours a running card becomes stale and says to open the app (the system limit is 8 hours).
- If Live Activities are switched off, play goes on as normal. No hint inside the game. Settings → 通知 may show one row 实时活动 · 已关闭 with a button to the system settings: list that row under "Shared entries" instead of editing the page.
- No sound. City Monopoly's own activity stays as it is, but never at the same time as a run.
- Tests: mapping with and without a team, one activity at a time, 20 minutes, stale time, decoding old content.

## sys-shortcuts: Siri and Shortcuts

Branch `ui/new-ui1-shortcuts` from `origin/ui/preview-1220`. Files: `App/QuestAppIntents.swift`, `Core/QuestWidgetControlIntent.swift`, `LiveActivityWidget/QuestControlWidgets.swift`, `Resources/AppShortcuts.xcstrings` (you may edit that catalog, it belongs to this lane).

- Add `OpenMyTicketsIntent` (opens the ticket list) and `WhereIsMyTeamIntent` (opens the team of a running session if there is one, else my teams). It opens the app page only: Siri never says or shows a position. Keep the three existing ones: five shortcuts in all.
- Check where each of the five really lands in the new screens (`CheinRoute` page ids) and fix the ones that land on an old or missing page. A signed-out person gets the page's own sign-in and then returns to the page.
- Natural phrases in Chinese and English, each with the app name, plus a short title and an SF Symbol. Nothing about buying.
- The control 打卡 opens the ticket list today. Rename it 我的票 with the ticket symbol, keep its kind identifier so that placed controls keep working.
- Tests: each intent maps to an existing page id; the phrase catalog has both languages for every phrase.

## sys-spotlight: find themes from iPhone search

Branch `ui/new-ui1-spotlight` from `origin/ui/preview-1220`. New file `App/TopicSpotlightIndexer.swift`; small edits in the App file that loads the public theme list and in the one that handles links (`App/NativeSessionLinkIntake.swift`).

- Index only public themes that any visitor can see in the theme list, with title, city, one short line and the cover. Never index anything about the member (tickets, teams, walks, messages).
- Leave out themes the app hides because a stop cannot be completed, and remove a theme from the index when it disappears from the list. Rebuild when the language changes. Remove the whole index when the feature is switched off.
- iOS 18: an `IndexedEntity`. iOS 17: `CSSearchableIndex`. One source for both, so that a theme never shows up twice.
- A tap opens `topic-detail`, back leads to the theme list. A theme that is gone shows the page's own missing state.
- Work in the background, in batches, only when the list really changed (store a digest). Tests for the filter, the digest and the removal.

## u10-neutral: one set of neutral greys in CheinDesign

You are a U10 lane: you MAY edit `CheinUI/Sources/CheinDesign`. Branch `ui/u10-neutral-1222` from `origin/ui/u10-contrast-1222` (#634 changes colours in the same files). Merge after #634.

- Four drafts (#650, #660, #661, #672) carry their own private greys because the player palette is warm and the approved drawings are neutral. Read those four files (`PlaceCardPalette.swift`, `L19TeamPanelPalette.swift`, `JourneyReportPalette.swift`, and the private colours in #672) and add ONE named neutral set to CheinDesign that covers them: ground, sheet, card, control, field, row, line, avatar, three text levels, tick marks. Merge values that differ by a hair; list old value → name in the PR.
- Every text level reaches 4.5:1 on every surface it may stand on; the third one only for marks and disabled text. Add that to the existing contrast test.
- Add a white primary tile button (54 pt high at the default size, radius 14, grows with Dynamic Type) if CheinDesign has none that fits.
- Do not change any existing colour and no page. The four pages switch over in a later lane.

## play-chapter: the chapter page in live play (phone A2 in `ui1-play/index.html`)

Prototype `proto/ui1-play-chapter` and native `ui/new-ui1-play-chapter` from `origin/ui/new-ui1-play-story` (#693). First check whether the live play page already opens a chapter somewhere (also look at #580 and #593); if it does, restyle that instead.

- Phone A2 without anything invented: chapter picture on top, small line with the chapter number, title, the text, and the narration bar when the chapter has a recording. All from `PlayChapter` as the server sends it. No picture: the page starts with the title.
- It opens when the server unlocks a chapter and from the list of chapters already read. Locked chapters show their title only when the server sends it. Close is leading and returns to the map.
- Reading size follows Dynamic Type, lines are not wider than about 36 Chinese characters, and the reading position is kept while the run is open.
- Narration never starts by itself. It stops when the page closes. Reuse `L19Narration.swift`.
- Tests: which chapters are listed, locked ones, no picture, no text.

## st-wechat-reconfirm: confirm an account deletion with WeChat (App Store requirement, allowed exception)

Native only, branch `ui/st-wechat-reconfirm` from `origin/ui/st-account-delete` (#706). Merge after #706.

- Today `WeChatSDKAuthAdapter.start` refuses unless `WeChatAppAuthContext.permitsLogin`, which needs a signed-out session. A member who signed up in the app with WeChat and has no phone number therefore cannot delete the account in the app.
- Add a second, separate purpose: a signed-in member confirms who they are, only for deleting the account. It returns the one-time WeChat code to the delete page and does nothing else: no sign-in, no session change, no token, no profile update, no account switch. The normal sign-in path keeps every check it has.
- Tie each request to its purpose, the member id and a fresh `state` value. A reply with another state, for another purpose, after the member changed or signed out, or later than the page's time limit is dropped. One request at a time. Cancel in WeChat = back to the page, no error.
- Then add `.wechatApp` to `AccountDeleteProofMethod.thisPhone`, only when WeChat is installed and the SDK is configured. WeChat not installed: that method is not offered, and the one-line fallback stays.
- The server checks that the WeChat account is the member's own (`DEREGISTER_WECHAT_APP_FAILED` otherwise). Never log or store the code. Any failure needs a new code and a new `requestId`.
- Tests: the sign-in path is unchanged; a reply for the wrong purpose, state or member is dropped; the code reaches apply once; not installed → not offered.
