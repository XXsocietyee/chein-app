# Roam redesign after Nike Run Club + 老城记忆 as a real feature (owner 2026-12-17)

Checkout: this folder (sparse: `proto/` + `handoff/`), branch `proto/roam-nrc` from `origin/swift/cheinui-only`.
Edit only `proto/` (+ the handoff files below). Commit on this branch (don't push); end commit messages with
`Co-Authored-By: Grok <noreply@x.ai>`.

## Owner's words
"The page needs a redesign. For the roaming section, look at NRC (Nike Run Club) for reference — the current page
design is really poor." And for 老城记忆 (`impact-memory`): option B = a real native feature with server data
(not local-only, not dropped).

## References (look at every image)
`handoff/nrc-refs/nrc-1.jpg … nrc-8.jpg` (Nike Run Club iOS, from Mobbin):
1–2 Run tab: huge italic number (goal distance) over a soft faded map, one big round START button, small round
settings / music buttons either side, a goal chip under it, segmented "Start a Run / Guided Runs".
3 In-run: full-bleed colour, giant distance, pace / time / BPM row, pause / lap buttons.
4 Run summary: date line, title + edit, giant distance, 3×2 stats grid, map with the route coloured by pace, km/mile
markers, start (green) / end (red) dots.
5 Route detail sheet: map up top, metric chips (pace / elevation / BPM), split graph with max/min.
6–7 All Activity / Recent Activity: grouped by month with month totals (runs · distance · pace), cards with
thumbnail, date, title, 3 stats, badges row.
8 Activity period picker: W / M / Y / All segmented, wheel picker sheet, big total.

## What to redesign (prototype pages in `proto/pages/roam-journey/*` and `proto/pages/impact/*`)
Find every page in the roam section: the 漫游 root tab (`roam`), `roam-start`, `roam-map`, `roam-session` (the live
walk), `roam-history`, `roam-passport`, `roam-nearby`, `official-routes`, `tools-monthly-recap`, `impact-month`,
`impact-memory`, plus their sheets. Rebuild their layout in the NRC language adapted to a city WALK, not a run:
- Roam tab = NRC Run tab: big italic number (today's / goal km or "城市点亮 %"), faded DARK map behind
  (the game map is dark — owner rule), one big round 开始漫游 button, side circles (设置, 路线/附近), segmented
  自由漫游 / 官方路线.
- Live walk = NRC in-run: giant distance, time / pace / 点亮 row, pause; keep the City Fog game (fog reveal) — it is a
  separate game from City Monopoly, never mix them; City Fog has NO turn-by-turn navigation (owner).
- Walk summary = NRC summary: giant km, stats grid (时间 / 配速 / 点亮街区 / 印章 / 店铺 / 步数), dark map with the route
  and start/end dots, then 路线详情 sheet with splits.
- History = NRC All Activity: month groups with totals, cards with map thumbnail + 3 stats + stamp/badge row,
  W / M / Y / 全部 period sheet.
- Passport / monthly recap / impact-month: same type scale and stat-grid language.
Keep every existing state (loading / empty / error / signed-out / offline …) and every pop-up; restyle them.

## Owner rules that override NRC
Dark UI (black / graphite, not NRC's white); primary buttons are WHITE pills (owner decision 25) — NRC's yellow START
becomes a white round button (black label); accent colour only for data (route, progress). Buttons not swipes. No UI
sounds (haptics via `P.haptic`). No Google Fonts/CDN — get the bold italic numerals from the system font
(`font-style: italic; font-weight: 900`, tight tracking). Copy zh primary; English in `proto/i18n.js` (ONE line
`window.__EN={...};` — parse with Python json, merge, re-dump ensure_ascii=False, utf-8).

## 老城记忆 (`impact-memory`) — real feature (option B)
Today it is a static mock of a building-year map (community finds, building years, confirmations). Redesign it in the
same language (a "memory" summary like an NRC run summary + a list like All Activity: buildings you found, year,
photo, confirmations by other players, your contribution count) with states: empty (no finds yet), loading, error,
offline, signed-out, pending-review (your find awaits confirmation), confirmed, disputed. Then write
`handoff/IMPACT-MEMORY-API.md`: the data model and REST endpoints the server needs (list my finds, city map layer,
submit a find with photo + location + year guess, confirm/dispute another player's find, moderation states), with
request/response JSON and error codes. This is a spec only — do not touch any backend repo.

## Verify + report
`node -e "new (require('vm').Script)(require('fs').readFileSync('<file>','utf8'))"` per edited JS file. Serve
`python3 -m http.server 8830 --bind 127.0.0.1 --directory <this folder>/proto` and look at your pages in simulator
2337B386-AC5F-4417-B8B8-012A8DB888BD (`xcrun simctl openurl … "http://127.0.0.1:8830/index.html?phone&v=<random>#/<page>"`,
`xcrun simctl io … screenshot <file>`). Keep load light (one server, short sessions). Write
`handoff/GROK-ROAM-NRC-REPORT.md` (pages redesigned, states kept, review URLs, open questions) and commit.

## Addendum (owner shared these references while you work — fold them in)
Videos you cannot watch; the ideas are described here:
1. Walking isochrone (Apple Maps concept, @matteodotsui): on the roam tab, drag out from your location dot and the map
   shades everywhere you can WALK in that many minutes; release, and nearby search / official routes only show places
   reachable in time ("20 分钟后有约？松手只看来得及走到的地方"). Use it on the Roam tab as the primary goal setter
   (big italic minutes number = the NRC big number), with the reachable area as a soft lit region on the dark map.
2. Storefront detect (@gilgNYC, MapKit + Core Location + Shop MCP): when the player is at / next to a partner store
   (merchant, City Monopoly shop), a store card slides up with its live catalog (passes, items, menu) and
   到店自取 / 寄送 choices. Add this as a roam / walk state ("到店了") with a bottom sheet; data is fixture.
3. Fog-of-war toggle (@Nal_uh): City Fog's walk map gets a one-tap 迷雾 on/off toggle (fog only in City Fog).
4. Liquid header (@Deslinz_): in history / 老城记忆 lists the big header melts away (shrinks, fades into the nav bar)
   as you scroll into the full list; it comes back on pull-down.
5. Mail-style tabs (@protoduct_ai): segmented tabs where only the selected tab shows its name and the others shrink
   to icons; tapping the selected one again switches to "all". Use for 自由漫游 / 官方路线 / 附近 on the roam tab.
Motion: press feedback on touch-down, follow the finger 1:1 when dragging, keep release velocity (springs via
`P.spring`, no CSS keyframes for gestures) — "it should feel like an Apple product".
