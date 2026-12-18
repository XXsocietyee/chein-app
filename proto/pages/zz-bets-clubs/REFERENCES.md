# Bets 3 + 5 — references per page (club loop · creator mini-templates)

Written before any page was drawn. Every page below follows a named reference; nothing is designed from scratch.
Mobbin flows were opened in headless Chromium (screens render without login); screenshots were only looked at and
are not in the repo. Inside the app, everything that already exists in the mini-program keeps its design
(club pages, stations, teams, the full publish editor) and is only extended.

| Page id | Follows | What is copied |
|---|---|---|
| `club-event` (event card / RSVP, also the landing page of a shared link) | **BFF · RSVP's** (mobbin 513884ca) | Layout top to bottom: square cover art centred, two-line title, then an icon list — host club, "Created by", date + time range, place with grey address line, link, "7 people are going" — then a row of faces, then **three equal outlined RSVP pills** "Next time / Interested / I'm going". Tapping the faces opens the RSVP list with a **3-way segmented control Going / Interested / Next time** and a plain name list. Header: × left, share + … right. |
| | **Partiful / Luma** (partiful.com, lu.ma — "One link. Everyone's in.") | The event works as a web landing page from one link: no install, RSVP first, then "get the app" is secondary. Luma's guest-list faces with "+N" and the host block. Post-event **photo wall** on the same link (Partiful "photo roll"). |
| | **Apple Invites · event settings** (mobbin 250161e5) | Host settings as an inset-grouped list in a tall sheet: Additional guests (menu None/+1…+5), **Approve guests** toggle with grey footnote, Privacy (hide cover until opened), Event management (Duplicate / Cancel event / Pause replies). |
| | **Givingli · RSVP options** (mobbin 434ce89c) | Settings entry from a gear on the cover; "Allow guests to bring others" toggle reveals a "Maximum total people per RSVP" picker shown as a small wheel sheet with a Done pill. |
| `club-calendar` (subscribe to club calendar, upcoming list) | **Luma calendars** (lu.ma calendar pages) + **Apple Invites** | Club calendar header with a single **Subscribe** pill; upcoming events as date-tile rows (month/day tile left, title + time + place, RSVP state right). Subscribe sheet offers "Add to Apple Calendar (subscribe)" and "Follow in app" — Luma's two ways to subscribe. |
| `meetup-checkin` (check-in at the meetup + leader medal) | **Pokémon GO Campfire check-in** (gonintendo.com/contents/42035) | Check in at a community meetup → you get an event-only reward and an **in-game medal you level up by attending more meetups**. Copied: check-in is location-based at the meetup, the reward is a stamp ("attended in person"), medal with levels (bronze → silver → gold → platinum by meetups attended / hosted). |
| | **Strava / Apple Fitness award sheet** pattern (already used by the prototype's medal sheets) | Result as a full-screen cover with the stamp, then "Done". |
| `station-legend` + Local Legend row on `poi-detail` | **Strava Local Legend** (support.strava.com 15401751) | Rule copied exactly: **most visits in a rolling 90 days, regardless of speed**; visits older than 90 days drop out; only public check-ins count; **opt-out** ("Leave Local Legends") in … and in privacy settings; a station created recently shows "fewer than 90 days of data". Segment page → a "Local Legend" section naming the leader; tap → your efforts vs the legend ("you: 4 · legend: 9"), with a 90-day bar chart. Laurel badge next to the name. |
| `pickup-teams` (find teammates on a game) | **Pokémon GO Party Play** (pokemongohub.net party-play guide) | Host creates → gets a **code / QR to share with nearby players**; others **Join → scan QR or enter code**; host starts; party has a size cap (we use ≤ 5) and **ends on its own** (Party Play ~1 h; ours dissolves when the game ends). Activity summary at the end. |
| | Existing `team-detail` / `team-join` (mini-program `pages/team/*`) | Seat circles with dashed open seats, 队长 badge, 公开招募 / 仅邀请, join / leave copy, "退队不会同步退票". |
| `mini-template` (quick 3–5 stop builder) | **komoot · creating a route** (mobbin 73ddca56) | Map with a top hint bar **"Tap the map to add a point"**, search field on top, POI card slides up with **Start here / Set as destination** → ours: "设为第 1 站 / 加到路线". Floating "Plan new route" pill. |
| | **AllTrails · custom route** (mobbin b354a087) | Empty state toast **"Tap two points on the map to start building your route"**, bottom card with Length / Est. time live counters and a disabled Save until valid; tapping a place opens a sheet with photo and **"Add to route"** pill. Undo / redo round buttons on the map edge. |
| | **Placify · adding a route** (mobbin 456e401c) | Three stat tiles **km / min / Places** under the map, numbered stops 1-2-3 on the line, onboarding cards "Start point" / "More stops", Cancel + Generate pills. Reorder stops by drag. |
| | **Geocaching Adventure Lab** (labs.geocaching.com; adventurelab.org is parked) | Fixed size: **5 locations**, each with a question whose answer unlocks it, linear or any order, journal text after each. Ours: 3–5 stops, each stop = question / photo task / scan. Goes to review before it is live. |
| `walk-record` (record a walk → mini template) | **Pokémon GO Routes · Make a Route** (pokemongo.com/routes) | Steps copied: **choose a start point → hit record → fill out info → submit for review → once accepted others can follow**. Ours adds "drop a stop here" while recording. |
| | komoot Record tab (same flow screens, tab bar "Record") | Big record button, live distance / time, pause / finish. |
| `template-fork` ("Use this template" + credit chain) | **Mario Maker course codes** / **Roblox "Uncopylocked" places** | A published course has an ID you can play or (Roblox) copy into your own place; the copy keeps a **"based on @author" credit** that cannot be removed. Template card shows **"based on @a ← @b" chain** and **"running in N cities"**. |
| | Pokémon GO Routes (follow a local Trainer's Route) | Copying a route keeps the original creator's name on it. |
| `creator-page` | **Mario Maker maker profile** (plays, likes, Maker points) + **Roblox creator dashboard** (visits, favourites) + komoot profile stats | Header with avatar + handle, stat strip (plays / completions / cities / forks), segmented My templates / Forked from me, rows with per-template counts. |

## Pop-up type per page (A–F rule, `handoff/LANE-POPUPS-TALL.md`)

| Where | Pop-up | Type |
|---|---|---|
| RSVP list (Going / Interested / Can't) | list > 6 rows | D tall |
| Add to calendar | ≤ 6 choices about an action just started | B action sheet |
| Share event / template | iOS share sheet with 3:4 and 9:16 exports | D tall (share card + targets) |
| Event settings (host) | inset list form | D tall |
| Subscribe calendar | two options + one-line explanation | C medium |
| Location permission for check-in / legend / walk | system permission | A alert (system) |
| Location-history consent for walk recording | own consent with delete | C medium |
| Check-in result + stamp | immersive result | E cover |
| Leave team / delete walk / cancel RSVP when paid | destructive confirm | A alert |
| Create pick-up team | short form (size stepper + one toggle) | C medium |
| Join by code | one-line input | C medium |
| Mini-template stop editor | form | D tall (unsaved-input guard) |
| Mini-template builder itself | multistep publish flow | pushed page with steps (F) + E preview |
| Fork to my city | city picker + credit line | D tall |
| Local Legend explainer + opt-out | short info | C medium; opt-out confirm A |

## Regions (`?region=cn|us`)

- Share targets: cn → 微信 / 朋友圈 / 小红书 / 抖音 / 存图; us → Messages / Instagram Stories / TikTok / WhatsApp / Save image. Both via the iOS share sheet, both export 3:4 and 9:16. **No reward for sharing.**
- Calendar: cn → iOS 日历 (订阅) / 下载 .ics; us → Apple Calendar / Google Calendar / Outlook / .ics.
- Paid meetups: cn → 微信支付 / 支付宝; us → Apple Pay / card (a real-world ticket, never IAP).
- Location consent: cn shows the PIPL separate-consent line for location history; us shows the plain iOS line.
