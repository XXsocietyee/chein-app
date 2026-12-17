# Navigation round 2: inside the existing pop-up map window, not full screen (owner 2026-12-17)

Checkout: this folder (sparse: only `proto/` and `handoff/`), branch `proto/game-nav-2`, based on
`origin/swift/cheinui-only`, which already contains round 1 (`proto/pages/gameplay/nav-turn.js` = `GP.turnNav`,
full-screen Apple-Maps navigation in `play-session` / `orienteering` / `roam-session` / `play-nav`, dark maps,
report `handoff/GROK-GAME-NAV-REPORT.md`) and the fix that the arrival CTA `.tn-go` is a white pill with black text.
Edit only `proto/`. Commit on this branch (do not push); end commit messages with `Co-Authored-By: Grok <noreply@x.ai>`.

## Owner's decisions
1. "Navigation doesn't need to be full-screen. The pop-up map window we implemented previously already handles this
   well." → Find the game's existing pop-up / floating map window (the map card or sheet the story / theme-world game
   opens over the game, e.g. from a 地图 button or the next-stop row — search `proto/pages/gameplay`, `proto/games`,
   `zz-games.js`). Put the turn-by-turn content INTO that window: maneuver row (arrow, distance, street, next-turn
   strip), route line + puck + destination pin on its map, ETA / remaining time / distance, 结束导航, recenter. The game
   stays visible behind it. Keep reroute / weak GPS / paused / arrival states inside the window (arrival: 到达 +
   开始这一关 as a white pill). The Dynamic Island keeps showing the next maneuver. Remove the full-screen takeover
   (`play-nav` page and the full-screen `nav*` states) or turn those review states into the pop-up version.
2. Story flow (故事 / play-session, theme-world game): walking to the next stop opens this pop-up navigation by itself.
3. City Fog (城市迷雾, `city-fog`, roam fog session `roam-session`): NO navigation. Remove 开始导航 and any automatic
   navigation from the fog game and the roam fog session. Keep the dark map.
4. City Monopoly (城市大富翁, `monopoly`): needs navigation — when the player heads to a shop / tile, open the same
   pop-up navigation inside Monopoly's map pop-up; its hints already go to the Dynamic Island — stay consistent.

## Rules
Native iOS look; white primary pills; Revolut-style dark pop-ups; haptics via `P.haptic`, NO sounds; no Google/CDN.
English for new copy in `proto/i18n.js` (ONE line `window.__EN={...};` — parse with Python json, merge, re-dump
ensure_ascii=False, utf-8).

## Verify
`node -e "new (require('vm').Script)(require('fs').readFileSync('<file>','utf8'))"` per edited file. Serve on a port
you have not used before (Safari caches per origin): `python3 -m http.server <port> --bind 127.0.0.1 --directory
<this folder>/proto`, open `http://127.0.0.1:<port>/index.html?phone&v=<random>#/<page>?state=<state>` in the
simulator given in your prompt (`xcrun simctl openurl <udid> …`, `xcrun simctl io <udid> screenshot <file>`). Keep it
light: the Mac froze earlier under heavy load — one server, short sessions.

## Report
Append a "Round 2" section to `handoff/GROK-GAME-NAV-REPORT.md` (what changed, review URLs, open questions) and commit.
