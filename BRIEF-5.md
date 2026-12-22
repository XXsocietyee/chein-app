# ui-1 lanes, 2026-12-22, part 5: City Orienteering gets three screens and its own channel

Read `BRIEF.md` first ("Rules for every lane" applies here too), then open `ui1-citygame/index.html`: ten phones, A1 to C5. They are real HTML, so read sizes, copy, colours and motion from the code. Copy them; do not redesign them. You own ONE lane below.

## What the owner asked for
City Orienteering becomes three screens side by side: messages, story, pet. Story is the owner's finished game page, byte-identical. A separate in-game channel shows who else is in this game and lets you invite them.

## Shared ground (all three lanes)
- The container exists: PR #723, branch `ui/games-shell-1222`. Read `CheinUI/Sources/CheinRoute/CheinCityShell.swift`, `CheinCityStory.swift`, `CheinUI/Sources/L19Games/L19CityPager.swift` and the last chapter of `docs/games/GAME-HOST-1222.md`. The segmented control, Close, paging and pausing are already there: do not build them again and do not edit those files.
- Native branch starts from `origin/ui/games-shell-1222`; draft PR into `ui/preview-1220`; first line of the body: "Merge after #723".
- Newest commit of #723 (b6b0873ec, 13:06 UTC; merge it if you started earlier) has two things you need: `fill(messages:pet:channel:notice:)`, where `notice` is drawn under the bar over all three screens and takes touches only where it draws, and `.cheinHoldsCityGame(while: sheetIsOpen)`, which pauses the game while a sheet over it is open. Messages and Pet can be swiped sideways everywhere: a row that scrolls sideways fights with that, so let chips wrap onto a second line instead of scrolling.
- Prototype branch starts from `origin/proto/studio-1221`; draft PR into it.
- New native files go into `CheinUI/Sources/L19Games/` with your prefix, live data into the App target (`App/CheinData…Live.swift`, look at a neighbouring file for the pattern). `L19Games` cannot import `L06Messages`; only the App target sees both.
- The names below are fixed, because the lanes are written at the same time and meet in lane city-messages:
  - `public struct L19CityPetScreen: View { public init(visit: CheinCityShell.Visit) }` (city-pet)
  - `public struct L19CityChannelButton: View { public init(visit: CheinCityShell.Visit) }` (city-channel): the round bar button with its number; it opens the channel.
  - `public struct L19CityInviteNotice: View { public init(visit: CheinCityShell.Visit) }` (city-channel): phone C4.
  - `@MainActor public final class L19CityPlay: ObservableObject { public static let shared }` (city-channel): the only place that talks to the server about this game. It publishes `available: Bool`, `team: L19CityTeam?`, `people`, `invites`, and does create, join, leave, invite, accept, decline, cancel, setVisible. `L19CityTeam` has `teamID: Int`, `conversationID: Int`, `isLeader: Bool`, `count: Int`, `code: String?`, `expiresAt: Date`.
  - `public protocol L19CityPlayData` (city-channel): one async function per route, a DEBUG fixture and a live version in the App target.
- Never say 在线 / online. "In this game now" only for people the presence answer returned. Never show or send a location, distance, station or progress of anybody.
- iOS 26 bar buttons are glass by themselves: do not add a second background. iOS 17 to 18 get the round grey one from the drawing.
- Player side is dark, black and white and grey. Pictures of found objects and of the character keep their colour.
- Haptics: light tap on send, invite, poke; success on "in the team". No sounds.
- Commits carry `[skip ci]`. Do not start or re-run a macOS workflow. State "not compiled" in the PR.

## Server (contract; do not call any server yourself)
All behind the switch `playTogether` in `/api/config/features`, off by default. While it is off, or a route answers 404, `available` is false and nothing about teams, people or invites is shown.

Teams: `POST /api/play/crew/create {requestId}` · `POST /api/play/crew/join {code}` · `GET /api/play/crew/status?teamId=0` · `POST /api/play/crew/leave {teamId}`. Answer of the first three: `{teamId, conversationId, leader, count, code, expiresAt}`; `code` only for the leader; `expiresAt` in milliseconds, always read it, never assume a length. `leave` answers `{left:true}`; when the leader leaves, the team ends. Errors carry `errorCode`: `CREW_GONE` 404, `CREW_FULL` 409, `ALREADY_IN_CREW` 409, `CREW_CHANGED` 409, `CREW_BAD_REQUEST` 400, `CREW_OFF` 404. At most 4 people. The code has 10 characters from `[2-9A-HJ-NP-Z]`. Someone who left cannot come back with the old code. The contract is `docs/api/play-crew.md` in the backend draft #485 (12-22 14:09 UTC, same names as here). While the switch is off, create and join answer `CREW_OFF`, but status and leave keep working, so a player who is still in a team can always see it and leave it. There are no polls in the team chat.

Who is here: `POST /api/play/presence {scope, visible?}` → `{asked, visible, nextInSeconds, count, people:[{personRef, nickname, avatar, relation: TEAM|FRIEND|CLUB|NONE, invite: CAN_INVITE|SENT|IN_YOUR_TEAM|UNAVAILABLE}], invites:[{inviteId, from:{nickname, avatar}, scope, title, expiresAt}]}` and `POST /api/play/presence/leave {scope}`.
- `scope` = `{kind:"CITY_GAME", id:"orienteering", city:"<the app's current city code, left out when there is none>"}`.
- Call it when the game opens and then every `nextInSeconds`, only while the game is on screen and the app is active; call `leave` when the game closes.
- Send `visible` only in the call right after the player answered or changed the switch. `asked` false = show C1 when the channel is opened.
- `personRef` lives 10 minutes and only for this viewer: never store it.

Invites (come later than the rest; until then every `invite` is `UNAVAILABLE`): `POST /api/play/invites {requestId, scope, personRef}` → `{inviteId, state, expiresAt}` · `GET /api/play/invites` → `{received, sent}` · `POST /api/play/invites/{id}/accept` (same answer as a team) · `/decline` · `/cancel`. Errors: `INVITE_GONE` 404, `TEAM_FULL` 409, `ALREADY_IN_TEAM` 409, `INVITE_LIMIT` 429, `PERSON_UNAVAILABLE` 404.

After a timeout read the state first, then retry with the SAME `requestId`. 401 = signed out. 409 = read again.

An older engine for the same team routes lives on `origin/feature/questify-city-play-1220`: `App/StudioCrewRoute.swift` (`StudioCrewState`, `StudioCrewRoute`, code normalising, request checks), `App/StudioCrewView.swift` (retry and leave rules), `App/StudioCrewPhraseRoute.swift`, with tests in `Tests/AppUnitTests/StudioCrew*Tests.swift`. Take its rules and checks over (copy the small types, new names, path `/api/play/crew`), do not merge that branch, do not bring its screens.

## city-pet: the pet's cabinet (phones B1, B2, B3)
Branches `proto/ui1-city-pet` and `ui/city-pet-1222`. Files `L19CityPet*.swift`.
- The pet is the character of the running story, exactly as the owner drew it. The stills in `ui1-citygame/dolls/` were rendered from the owner's page: `cat0` to `cat3` (four poses), `postman0`, `clock0`, `grandpa0`, `meter0`. Put them into `CheinUI/Sources/CheinAssets/assets/` the way that folder is used. Match by `Visit.story?.themeID` (read the ids in the owner's page, `proto/games`, read only). An unknown theme: name and lines without a figure. No running story: the cat, with the line that the story has not started, and a button that shows the story screen.
- What it says comes only from `Visit.story`: `opening`, `questions`, `replies`. Tap on the figure = a small hop and the next line. Never generate text, never give a clue or an answer, no AI label needed because nothing is generated.
- Shelf below: what this account has really found: read what the app already has (object cards, story endings, district stamps; look in `L04Passport`, `L21Collect` and their data protocols; put the reading behind a small protocol with a live version in the App target). Nothing found: one dashed empty place, no zero, no advertising. No hunger, no energy, no streaks, no reproach for staying away.
- 它记得 (B2): at most one short question after a finished stop, two or three answers to tap, and "不说" / Skip. Only an answer is remembered. A list with 忘掉 for each row and 全部忘掉 in the menu (asks once). Stored only on this phone, per account, removed on sign-out and account deletion. Say so in one line under the list. The question texts are fixed in the file, in Chinese and English, about taste (quiet streets, stairs, coffee), never about health, home, money, work or other people.
- 收工 (B3): in the ⋯ menu of the pet screen and after the last stop. A letter from fixed sentences with real numbers only: stops done and total from `Visit.story`, the distance only when the app itself recorded this walk, else that sentence is left out. Sign with the character's name. 收进柜子 keeps it on the phone; 信 opens the kept ones. A second 收工 on the same day updates that day's letter.
- Motion: slow breathing of the figure (scale about 1.012), the hop as a spring, the letter comes up once. Reduce Motion: none of them.
- VoiceOver: figure = button "白袜团长，戳一下", the line is read when it changes. Largest text size: line, questions and shelf scroll, nothing is cut.
- Tests: theme to figure, no story, nothing found, memory per account and removal on sign-out, letter with and without distance, last stop.

## city-channel: who is here, invites and the team (phones C1 to C5)
Branches `proto/ui1-city-channel` and `ui/city-channel-1222`. Files `L19CityPlay*.swift`, `L19CityChannel*.swift`, `L19CityInvite*.swift`, `App/CheinDataL19CityPlayLive.swift`. Also add `playTogether` to `LaunchFeatureFlags.knownKeys` with its test.
- Opens as a full-height sheet over the game, Close leading; the game pauses the way it does behind another screen (put `.cheinHoldsCityGame(while:)` on the channel button).
- C1, once per game: 让他们看到我 / 先不用. Both answers are sent, so it is not asked again. 先不用 leads to the same list. The switch at the bottom of C2 changes it at any time; off takes effect at once on screen, and if the call fails the switch goes back and says so.
- C2: up to 20 faces around the character, friends first, then same club, then others. Positions are fixed slots, so nobody jumps when the list is read again; no meaning in distance. Tap selects, then one button 邀请一起玩 with the person's name above it. After sending: 已邀请 · 10 分钟内有效 and 撤回. `UNAVAILABLE`: no button, only the name. VoiceOver and accessibility text sizes get a plain list instead.
- C3, nobody else here: this is the normal case. Four seats, the code (made by 创建队伍, `create`, only when the player taps it), 发给朋友 (system share sheet, text only: the code and the game's name), 我有邀请码 (one field, normalised, paste works). The code is not written to a log.
- C4, an incoming invite: a pill under the bar, on any of the three screens, for 8 seconds, then it stays as the number on the channel button and as the first row in the channel. ✓ accept, ✕ decline, both 44 pt, haptic. Accept while in another team: ask once whether to leave that one. `INVITE_GONE`: "邀请已过期".
- C5, in a team: seats, count, time left from `expiresAt` (a plain countdown in minutes, spoken once), people who are also here with + to invite, 去聊天 (calls `visit.show(.messages)`), and in ⋯ 离开队伍 with a question. The leader reads that the team ends for everyone; a member reads that the same code does not let them back in (离开后，不能再用同一个邀请码回来).
- Long press on a person: 查看资料 only if the app has their profile, 拉黑, 举报, with the app's existing block and report calls (`git grep -n "block" App Core` to find them). A `personRef` is not a member id: the server gets `POST /api/play/people/{personRef}/block` and `/report {reason, note?}` together with the invites. Use these two for people in the list; a 404 hides both entries.
- Declined and expired look the same to the sender: 已过期. Never "declined".
- States for every screen: loading, nobody, error with 重试, signed out (sign in, then back here), no network (last list is not shown as current).
- Tests: decoding of every answer above with missing and unknown values, ask once, polling stops in background and on close, same `requestId` after a timeout, code normalising, invite states, 404 hides everything.

## city-messages: the left screen, and putting all three together (phones A1, A2)
Branches `proto/ui1-city-messages` and `ui/city-messages-1222`. Merge `origin/ui/u3-channel-chat-1222` (#664, the chat) into the native branch and write "Merge after #723 and #664". Files `App/CheinCityScreens.swift`, `App/CheinCityMessages*.swift`.
- `App/CheinCityScreens.swift` calls `CheinCityShell.shared.fill(messages:pet:channel:notice:)`: at launch without `channel` and `notice`, and again with both once `L19CityPlay.shared.available` is true (an empty bar button would show as an empty glass circle). The one line that starts it goes under "Shared entries".
- Until the two other lanes are merged, use the names above behind small placeholders in one file `App/CheinCityScreensPending.swift`, and say in the PR that this file is deleted when they land. Better: when their branches exist (`git fetch origin ui/city-pet-1222 ui/city-channel-1222`), merge them and drop the file.
- In a team: the strip on top (faces, "我们队 · 3 人", time left), then the team's own chat with #664's hosted view (`U3TeamChat`, made for this screen: no bar of its own and a slot above the input). Do not build a second chat. The strip opens the channel. Merge the newest commit of #664: the call is `U3TeamChat(conversationID:, kind: .team | .group | .person, open: { page, params in … }) { yourControls }`; give it `.id(conversationID)`; it never navigates, `open` tells you what was tapped and you show it over the game.
- That chat is not connected to live data yet: in a release build it says messages are unavailable. So the team chat stays behind `L19CityPlay.shared.available` (off in release until the server switch is on), and a recent conversation is opened with the route the Messages tab uses today: page `im-chat`, context `["conversation": id]`.
- Quick phrases above the input: only phrases the server's catalogue returns, sent through its own route to the whole team. The server gets `GET /api/play/crew/phrases` and `POST /api/play/crew/phrases/send {teamId, conversationId, phraseId, requestId}` in a later draft (built in: 准备好了, 等我一下, 我到了, 需要帮忙): build the row against a small protocol with a DEBUG fixture and a live version for these two routes, and leave the row out when the catalogue answers 404 or is empty. The button says who gets it: 发给全队.
- No team, switch on: "还没有队伍", one button 找人一起玩 (opens the channel), and below it the player's recent conversations.
- Switch off: only the recent conversations, from the list the Messages tab already reads (`App/CheinDataL06MessagesLive.swift`); a tap opens page `im-chat` over the game (see above), Close or back returns to this screen. No conversations: one plain line. Signed out: the app's sign-in state, then back here.
- There is no number on the word 消息 in the first version.
- The invite pill from city-channel lies over all three screens. Pass it as `notice` in `fill`.
- The keyboard moves only this screen. A draft survives going to Story and back.
- Prototype: page `city-screens` with the three screens, the owner's page in a frame in the middle (it stays unchanged), and the pages of the other two lanes mounted by their page ids `city-pet` and `city-channel` when they are registered.
- Tests: which state is shown for switch off / no team / team / team ended / signed out, fill without and with the channel, draft kept.
