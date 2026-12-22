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
- The demo message is not shown when the app takes over. If no picture can be made: `没能生成图片，请再试一次` /
  `Couldn't make the picture. Try again`. If Photos access is refused, use the copy in `CheinPhotoSave.denied`.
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
- Reasons: 打不开 / Won't open · 卡住了 / Got stuck · 画面不对 / Looks wrong · 声音不对 / Sound is wrong · 其他 / Something else (note required).
- Two ways in: a row `报告游戏问题` / `Report a game problem` under the TestFlight games in 关于, and a button on the
  `recover-web` screen, where the game is already chosen. Nothing is added over the games themselves.
- Sends `POST /api/support/ticket` (`type`, `contact`, `orderId`, `content`; exists on the server's master branch, guests
  allowed). `content` holds the game, reason, note, app version and iOS version. The answer's `ticketNo` is shown.
  Sending, failed (keeps the text, try again) and sent are all visible states. Never send twice for one tap.

## G7 Count starts, finishes and failures

Waits for #614 (usage records only with consent). Do not add any counting before that.

## G8 Open a game by link

- `chein://mp/games/monopoly`, `chein://mp/games/mist`, `chein://mp/games/orienteering`. Other names are rejected as today.
- The link only opens the page. The page's own gate decides, so an App Store build shows the existing "not available" screen.

## G9 Tell English players the game is in Chinese

- App language English: the first time each game is opened, a system alert: `This game is in Chinese` /
  `The game itself has no English version yet.` with `Play` and `Not now`. Remembered per game on the phone. Not shown in Chinese.
- The rows in 关于 say `Local game · In Chinese` in English (the owner wants the games labelled 本地试玩 / Local game).

## Three screens: messages, story, pet (City Orienteering only)

- Owner, 12-22: City Orienteering becomes three screens, 消息 / Messages · 故事 / Story · 宠物 / Pet, plus an in-game channel.
  Story is the owner's page, unchanged. The two side screens and the channel button come from the lane that draws them:
  `CheinCityShell.shared.fill(messages:pet:channel:notice:)`, at launch. Until then the game opens as a single screen. A second
  call (the channel once the server allows it) keeps an open game page. `notice` is drawn under the bar over all three screens.
- A sheet in front of the game pauses it with `.cheinHoldsCityGame(while: sheetIsOpen)`: the same pause as behind another screen.
- `L19CityPager` is the system page view controller. A visit starts on Story. The segmented control in the bar always works;
  Messages and Pet can be swiped anywhere, Story from the left and right edge. No swipe starts in the middle of Story: a
  sideways drag there turns the game's own pages, and its maps, dice, pictures and pet are dragged too.
- The game pauses when another screen has settled (the G3 pause) and goes on when Story is back. The phone may dim meanwhile.
  Closing from any screen keeps the game paused. A page that finishes loading behind another screen is paused as well.
- The edge swipe (`CheinCityShell.shared.storyEdgeSwipe`, on) starts on two clear native strips, 16 pt wide, over the game's
  empty side margins. The game gets no touches there, so none is ever taken away from it. Holding the touch back with a gesture
  recognizer does not work: a web view hears of a touch first.
- Tried on a simulator, 12-22, with a small test app around the unchanged page: both edges, over the chapter, the map, the d20 and
  the cat; middle drags on each; swipes back; the text field. No touch stayed open, no screen jumped, the page was not reloaded.
  Not tried: a real iPhone, sound, the whole app.
- `Visit.story` tells the side screens where the player is: theme, chapter, stops done, next stop, the character and its lines.
  It is read from the page when the screen changes, and never holds answers, clues or later chapters. Nothing is stored.
- The game starts below the bar, like Monopoly and Mist, so its own title row stays visible. The keyboard never resizes it.
- "In this game now" needs a source from the server. Until one exists the screens show members, never 在线.
- To check on an iPhone: the web page is not reloaded when the screen changes, sound stops and returns, the title row is free
  of the bar, a drag on the map or the pet never changes the screen.
