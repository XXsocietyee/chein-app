# Game navigation report

Feature commit: `9e82672aa8422dd83f88e6f15e6c7fe2ad83c73b` on `proto/game-nav`.

## Shared component

`GP.turnNav` in `proto/pages/gameplay/nav-turn.js`. One component draws the Apple Maps chrome: maneuver banner (arrow, distance, street, next-turn strip), route line, puck with heading cone, destination pin, bottom card (ETA, remaining time, remaining distance, 结束导航), and recenter / compass / overview. Walking is simulated. Springs use `P.spring`. Turns and arrival call `P.haptic`. No sounds.

Pages that embed it:

- `play-session` — walk to the next story node (`story`)
- `orienteering` — walk the course (`orient`)
- `roam-session` — roam walk to 外滩源 (`roam`)

`play-nav` (`nav: false`) is the same component for pages that cannot host a nav state. Those pushes use the preset for the card: 步高里牌楼, 这家店, 上海图书馆, 外滩源, 老码头.

The finished games still own the default screen. `zz-games.js` keeps `play-session` and `orienteering` as the theme-world iframe, and serves `GP.turnNav` only for the nav states. A 开始导航 pill on that chrome, and on the 城市迷雾 and 城市大富翁 iframes, opens navigation. `orient-world` uses the story preset.

## States and review URLs

Serve `proto/` and open the phone frame. Example:

`index.html?phone&v=nav9e82672#/<page>?state=<state>`

| Page | States | What you see |
| --- | --- | --- |
| `play-session` | `nav`, `nav-arrive`, `nav-reroute`, `nav-weak`, `nav-paused` | Story walk on the dark photo map |
| `orienteering` | same five | Short course, 永嘉路 → 永嘉路路牌 |
| `roam-session` | same five | Dark vector map, route toward 外滩源 |
| `play-nav` | `navigating`, `arrive`, `reroute`, `weak`, `paused` | Story preset unless a card set the key first |

`#/play-session?state=nav` — maneuver banner, blue route, puck, ETA card. The island pill shows the next turn and the street (for example `83 m` and 陕西南路).

`#/play-session?state=nav-arrive` — 到达, the stop name, 步行结束，就在这里, 开始这一关.

`#/play-session?state=nav-reroute` — 已偏离路线，正在重新规划, puck offset off the line, then it springs back.

`#/play-session?state=nav-weak` — GPS 信号弱 / 到开阔处等几秒. The walk is frozen.

`#/play-session?state=nav-paused` — 导航已暂停 and 继续导航. The walk is frozen.

`#/orienteering?state=nav` and `#/roam-session?state=nav` — the same chrome on those maps.

Entry besides the review URLs: 开始导航 on the next-stop row, node and POI cards, the orienteering start, the roam dock, the meetup row, and the iframe pill. Starting the next chapter, or starting the orienteering timer, opens navigation on its own. The roam fog session stays up until 开始导航.

The Dynamic Island route activity reads `GP.turnNav.live` (glyph, meters to the turn, street). It re-renders once a second, so the pill can trail the banner by up to a second.

## Dark map

Photo walks use `proto/assets/gameplay/map-9914601-dark.jpg`. The roam vector layers (land, blocks, water, fog) are darkened in `proto/pages/roam-journey/_base.js`. No new asset and no runtime network.

## Open design questions

- Roam still opens on the fog session. 开始导航 is the way into turn-by-turn. Should a roam start already be navigating?
- The theme-world game has its own narrative walk overlay. This change adds 开始导航 on the iframe chrome and does not hook that overlay. Should that walk open `GP.turnNav` by itself?
- 到达 stays Chinese on purpose. A dictionary entry for that word would also translate unrelated copy. 预计到达 was already “ETA” and was left as it was.
- 城市迷雾 and 城市大富翁 are the embedded games. Their stand-in dark CSS is not the screen those routes open. Both games are already dark. 开始导航 there pushes `play-nav`.
- The roam live slice is about 14 minutes and 860 m. The brief’s sketch was about 12 minutes.

## Round 2

Turn-by-turn sits in the game’s floating window. The game stays visible behind a dim scrim. The full-screen takeover is gone.

### What changed

- `GP.turnNav` (`proto/pages/gameplay/nav-turn.js`) is a dark sheet: maneuver row, route, puck, destination pin, ETA / 剩余时间 / 剩余距离, 结束导航, and recenter. Arrival hides the maneuver row and shows 到达 plus a white 开始这一关 pill. Reroute, weak GPS, and paused stay in the same sheet. The side buttons sit above the card. The scrim ends navigation. The Dynamic Island still reads `GP.turnNav.live`.
- `play-nav` is that same sheet over a wordless dark-map stage.
- Story (`proto/games/world/index.html`): the next-stop card, once it is mostly on screen, opens the in-game map pop-up on its own. 走去下一站 does the same after a stop. The pop-up publishes the outer island. A shell review state does not also open that pop-up, because the iframe loads at home.
- City Fog: 开始导航 is gone from the fog game and from the roam fog session. `#/roam-session?state=nav` is the dark fog map, with no turn-by-turn. POI and meetup 开始导航 are unchanged and open the popup `play-nav`.
- City Monopoly: heading to a shop opens the same pop-up inside the board (`nav=go|arrive|reroute|weak|paused` on the iframe). There is no second shell sheet. The island still shows the next maneuver.
- No new English copy, so `proto/i18n.js` was not edited. 到达 stays Chinese. No sounds.

### Review URLs

Serve `proto/` on port 8823. Use a fresh `v=` for each URL so the walk restarts. Example: `index.html?phone&v=r2#/<page>?state=<state>`.

| Page | States | What you see |
| --- | --- | --- |
| `play-session` | `nav`, `nav-arrive`, `nav-reroute`, `nav-weak`, `nav-paused` | Sheet over the theme page. Island shows the maneuver. |
| `orienteering` | same five | Same sheet over the theme world. Arrival names 永嘉路路牌. |
| `play-nav` | `navigating`, `arrive`, `reroute`, `weak`, `paused` | Same sheet over a full-bleed dark map. |
| `city-fog` | `normal` | Dark fog game. No 开始导航. |
| `roam-session` | `nav` (and the other `nav-*` states) | Dark fog session. No turn-by-turn sheet and no 开始导航. |
| `monopoly` | `nav`, `nav-arrive`, `nav-reroute`, `nav-weak`, `nav-paused` | Sheet inside the board. Island shows the shop maneuver. |

Checked on simulator `B9EDBC65-4D27-40CB-9521-A41ED05EAE35`: go, arrive, reroute, weak GPS, and paused for the story sheet; orienteering go and arrive; play-nav arrive; city fog; roam fog; monopoly go, arrive, reroute, weak, and paused. A tap on 开始这一关 was not confirmed. The shared simulator had left the nav screen (a 结算 page was up) by the time the tap returned. 结束导航 and 开始这一关 still call the existing `tn-end` and `tn-begin` actions.

### Open questions

- The story pop-up opens when the next-stop card is about 55% visible, so the chapter text is not covered the moment the chapter opens. Say if it should open earlier.
- The live story walk runs go, then arrive. Reroute, weak GPS, and paused are review states of the same sheet. The in-game walk does not enter those phases by itself.
- Monopoly draws its route on a dark canvas inside the sheet. The board stays visible around it.
- With an active play session, City Fog and roam can still show the older distance pill on the island. That pill is `P.play.active`, not turn-by-turn.
