# What the app does around the city games

City Monopoly (`monopoly`), City Mist (`city-fog`) and City Orienteering (`orienteering`, `orient-world`) are the owner's
finished HTML games in `proto/games`. The app shows them in a web view (`CheinUI/Sources/L19Games/L19GameShell.swift`).
This file says what the app adds around them. It is the shared brief for G1 to G9.

## Rules for every change here

1. **Never edit a file under `proto/games`.** `Tests/ContractChecks/test_owner_games_untouched.py` must stay green and
   its manifest must not change. The app may only add its own script to the page (`WKUserScript`) and answer natively.
2. **Fail safe.** If a hook does not find what it expects, the game must behave as it does today. A script error must
   never reach the game: wrap every hook in `try`.
3. **No added sounds.** Haptics only (`CheinHaptic`). The games keep the sound they have.
4. **Apple Maps only** (MapKit). No other map app, no web map.
5. **No location, account id, token or player text** goes into a script, a log, a shared picture's metadata or a URL.
6. **System controls first:** share sheet, alert, sheet, list, text field. No hand-built copies. Buttons, not swipes.
   Black, white and grey; red only for errors. Every new string in Chinese and English (`CheinCopy`), short and plain.
7. **Do not change** `L19Session.localGameAllowed`, `cityGameAllowed`, `CheinCityGames.previewBuild`, `CheinDesign`,
   `play-session`'s real plays, the `play-hub` redirect, or `L19TeamPanel.swift` and `L19PlayMenu.swift` (another agent's).
8. **Small edits in shared files.** Put each feature in its own new file. In `L19GameShell.swift`, `L19Root.swift` and
   `AboutScreen.swift` add only the few lines that attach it, because several agents work here at once.
9. **Say only what is true.** No "saved" before it is saved, no "sent" before the server answered.

## How the page and the app talk

- Message channels already in use: `cheinHaptic`, `cheinNav` (see `L19GameHapticRelay`). Add one channel per feature and
  remove its handler in `dismantleUIView`, as the existing ones are.
- `L19GameGuard.install` runs last in `makeUIView`/`makeNSView` and loads the page. Add scripts and handlers before it.
- In all three games `function toast(...)` is a top-level function in a classic script, so `window.toast` can be wrapped
  after the page has loaded. The demo buttons end in these messages, which is where a hook can take over:

| Game | Message | Where |
|---|---|---|
| Monopoly | `地契图已生成 · 原型未接分享` | `data-a="share"` on a shop, `data-a="ctx-share"` in the long-press menu |
| Mist | `分享图已生成 · 原型没接分享` | `data-a="share"` on the result page |
| Orienteering | `（演示）已存到“照片”…` | `存到相册` on both finish screens |
| Orienteering | `（演示）长按图片即可保存` | `保存图片` in the share card |
| Orienteering | sign card pop-up `演示：小程序里这张签图会直接存进相册` | `保存到相册` in the daily sign game |
| Orienteering | `已生成分享卡片 · 发给朋友` | the Christmas card |
| Orienteering | `将打开地图 App：…` | `openInMaps(st)`; it calls `wx.openLocation({latitude, longitude, name, address, scale})` instead when that exists |

## G1 Share a picture, G2 save a picture

- **G1:** the share button opens the iPhone share sheet with the picture of the card the player is looking at.
- **G2:** the save button saves that picture to Photos (add-only permission) and then says `已保存到相册` / `Saved to Photos`.
- The picture is the card itself: use the page's own canvas when there is one, otherwise a `WKWebView` snapshot of the
  card's rectangle, taken when the button is tapped, before the card closes. No app chrome in the picture, no link.
- The demo message is not shown when the app takes over. If no picture can be made: `图片生成失败` /
  `Picture not created`. If Photos access is refused, use the copy in `CheinPhotoSave.denied`.
- The Photos permission text must name game pictures (`Config/Info.plist`, `Resources/InfoPlist.xcstrings`, tests).
- References: [Garmin Connect](https://mobbin.com/screens/39703e8b-2335-4d34-aaa5-71fbb271574c) (saved message),
  [Rodeo](https://mobbin.com/screens/7e9dc638-8fa0-4756-a54f-678a96e55bf3). No new page: the system share sheet already previews.

## G3 Leave a game and come back, G4 the screen stays on

- Closing Monopoly, Mist or Orienteering **pauses** the game. It keeps running state in memory until the app is closed.
  So the "progress isn't saved" question goes away for these pages; `play-session` keeps its own rules.
- One paused game at most. Opening a different one asks first:
  `打开「城市大富翁」会结束暂停中的「城市迷雾」。` / `Opening City Monopoly ends your paused City Mist game.` with 打开 / Open and 取消 / Cancel.
- Drop the paused game on a memory warning, on sign-out or account change, and when its web process ends.
- While paused: nothing plays, nothing vibrates, no timers draining the battery. On return the game continues.
- `CheinRoute` publishes which page is paused, so the lists can say `继续` / `Continue`. The TestFlight list in 关于 uses it
  first; the roam-tab tickets (another agent) read the same value.
- The game on screen also stands still while the app is inactive (a phone call, another app) and goes on from the same point.
- When iOS ends the web process of the game on screen, the app loads the game again once the player is back and says
  `游戏已重新开始` / `Game restarted`. A second end within 60 s goes to `recover-web`.
- The screen does not dim while a game is on screen and the app is active. It is reset on leaving, pausing and in the background.
- References: [Apple Games, Continue Playing](https://mobbin.com/screens/f91a738a-14e9-4594-9482-b94deaffd71f),
  [SiriusXM, Pick up where you left off](https://mobbin.com/screens/0636ea3b-2c49-4f31-bf98-e676366654be). No new page.

## G5 Open the next stop in Maps

- Orienteering's map button opens Apple Maps with walking directions to the stop. Give the page `wx.openLocation` and nothing
  else of `wx`, in the world game only. Check that no other code in the page changes behaviour because `wx` now exists.
- The page has already converted mainland coordinates to GCJ-02 (Hong Kong and Macau stay WGS-84). Follow the coordinate
  rule the app already uses for `MKMapItem.openInMaps` (see `App/CityKit/CityPropertySheet.swift` and its callers).
- Reject coordinates that are not finite or out of range. Limit the name to 80 characters.

## G6 Report a problem with a game

- One sheet: which game, what went wrong, an optional note, send. Structure from
  [Linktree](https://mobbin.com/screens/7720b121-0d31-4c8f-b176-fe0d884c0617) (short sheet, reasons, note, one button) and
  [DoorDash](https://mobbin.com/screens/c9f01a2f-af83-4b7a-b15a-5cef728b47ac).
- Reasons: 无法打开 / Won't open · 无响应 / Not responding · 画面异常 / Display problem · 声音异常 / Sound problem · 其他 / Other (note required).
- Two ways in: a row `报告游戏问题` / `Report a game problem` under the TestFlight games in 关于, and a button on the
  `recover-web` screen, where the game is already chosen. Nothing is added over the games themselves.
- Sends `POST /api/support/ticket` (`type`, `contact`, `orderId`, `content`; exists on the server's master branch, guests
  allowed). `content` holds the game, reason, note, app version and iOS version. The answer's `ticketNo` is shown.
  Sending, failed (keeps the text, try again) and sent are all visible states. Never send twice for one tap.
- References for the sheet: [Phantom](https://mobbin.com/screens/93ddbe65-1725-438b-b50b-fc7435d851f9),
  [Doji](https://mobbin.com/screens/fd2383ef-2e91-49e3-aec4-e8d1bd7dfe5e) (reasons as rows with a check, one button at the bottom).

## G7 Count starts, finishes and failures

Waits for #614 (usage records only with consent). Do not add any counting before that.

## G8 Open a game by link

- `chein://mp/games/monopoly`, `chein://mp/games/mist`, `chein://mp/games/orienteering`. Other names are rejected as today.
- The link only opens the page; the page keeps its own gate. Only TestFlight and Debug builds (`CheinCityGames.previewBuild`;
  Debug sets `QUESTIFY_CITY_GAMES_PREVIEW[config=Debug] = YES`) accept it. An App Store build refuses it like any unknown link
  (`CheinGameLink.request(for:)`), so no "not available" page opens.

## G9 Tell English players the game is in Chinese

- App language English: the first time each game is opened, a system alert: `This game is in Chinese`
  with `Play` and `Not now`. Remembered per game on the phone. Not shown in Chinese.
- The rows in 关于 say `Local game · In Chinese` in English (the owner wants the games labelled 本地试玩 / Local game).
- References: [talabat](https://mobbin.com/screens/4e35a445-bc69-465a-a54f-96fe36631f25),
  [Google](https://mobbin.com/screens/5f4af1fc-8765-4b2f-98c8-bd438fabba0f) (centred card, continue and cancel).

## The frame's own small screens

- **Loading:** nothing for 0.5 s, then the system spinner in white on the black ground, gone once the page has loaded;
  VoiceOver hears 加载中 / Loading once (`L19GameLoading`). References:
  [HBO Max](https://mobbin.com/screens/d968dfe0-6971-4b59-abef-6cc17088fbf0),
  [Matter](https://mobbin.com/screens/e4fd3387-c048-45ee-b586-da24ea8af4e7).
- **Leave question** (`L19RunClose`): references [AllTrails](https://mobbin.com/screens/d175103d-5b16-445a-b83f-8aaffe8c553e),
  [WHOOP](https://mobbin.com/screens/bf2d79da-8dc8-4b5e-8ddb-fbb92de5e0c5).
- **本地试玩 / Local game label:** reference [ASOS](https://mobbin.com/screens/90268a6f-2c27-4fed-a6d8-68825466cda9).
- **Closed notice** (`L19GamesClosed`, 暂未开放 and 返回): reference
  [N26](https://mobbin.com/screens/75120204-b0bd-4240-9b2f-8e3518fb8911). Only the last net: no way in opens a game page
  when `CheinCityGames.previewBuild` is false (`Tests/ContractChecks/test_city_games_ways_in.py`).

## Recovery screens (`recover-web` and the other play-session recovery states)

- Icon, short title, at most one short line, one main button (`L19PlayRecoveryView`). Without a play scope `recover-web`
  makes no claim about progress: 加载失败, 重新载入 and 退出.
- References: [DICE](https://mobbin.com/screens/ea0e8778-f4c7-4127-a2e2-a5eb6f8c73d6),
  [Facebook](https://mobbin.com/screens/4ecaa84d-2715-42a5-acb7-47b550651e00).

## The channel button (City Orienteering only)

- Owner, 12-22: the game fills the screen. The app adds one button, for the channel. The pet has its own button inside the game.
  No switcher, no swipe screens, no messages screen (they were built first and taken out again).
- The button (`L19CityChannelButton`, 46 pt, the kit's `.glass-btn`) stands at the right in the place of the game's own
  round ◐ button, and goes while one of the game's own sheets (navigation, photo stop, players, share card), its 外观与章节 panel or a chapter cover (`section.gate`, until 开始阅读 has taken it away, QA-418) is open (QA-348). Bottom left would lie on the pet's text field. The
  队伍 button has the same place, size and style (`L19GameColumn`), so nothing moves. The channel button replaces it once `L19CityPlay.shared.available` is true, so only while `playTogether` is on. Its number is `L19CityPlayRules.badge`: open invites, else how many others are in
  this game now. A real play (`play-session`) keeps its 队伍 button. Monopoly and Mist have no channel.
- The game's ◐ button (`.sidebtn`) is hidden in the app (owner, 12-24): the panel it opens is hidden inside the app by the game
  itself, so it did nothing and lay on the text of the photo stop and the chapter cover. `L19GameTidy` adds one display rule to
  the page; the game's file stays byte-identical.
- It opens a system full page (`fullScreenCover`) with its own close button. The page gets `CheinCityShell.Visit`: the page id, the
  language, `close` and `signIn`. A page from another module is set in `CheinApp.install`: `CheinCityShell.shared.channelPage`.
  Not `CheinRoute.view("channel")`: for a page of the frame that builds a second app frame with its tab bar, and drops the params.
- The game stays loaded under the page and pauses (the G3 pause). Anything in front of the game can pause it with
  `.cheinHoldsCityGame(while:)`; each holder lets go for itself, and the game goes on when none is left.
- The channel hears "game opened" and "game closed" from `L19CityVisitMark`, not from onAppear / onDisappear: the full page may
  count as the button disappearing, and leaving the game ends the player's open invites on the server.
- An arriving invite is drawn under the game's first row (`L19CityInviteNotice`).
- The frame is the approved page (`proto/pages/core/zz-games.js`): the game fills the screen and one round back button lies over
  it (12 from the left, 56 from the top). There is no navigation bar: it would take the taps of the game's own first row
  (back, sound, music). Monopoly and Mist start below the button, because it would cover their name and first counter.
- One back arrow at a time (`L19GameBack`): City Orienteering has its own arrow in the same place on every screen after the theme
  list. A page script reports it (it only reads the page), and the app's button goes until the arrow is gone. So the arrow leads
  chapter -> theme list -> out of the game. Tried in a browser with the owner's file: theme list, story, gallery, panel.
- 本地试玩 lies over the game for the first 4 seconds of a visit; it covered the map's name and the pet's name.
- To check on an iPhone: the game is not reloaded when the page opens and closes, sound stops and returns, an invite that was sent
  stays open while the page is open, the buttons in the title row react.
