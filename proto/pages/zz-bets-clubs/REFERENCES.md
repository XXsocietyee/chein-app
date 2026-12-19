# Bet 3 — references per page (club loop)

> 12-19: the bet 5 creator pages (mini-template, walk-record, template-fork, creator-page) were removed on owner feedback ("we already have our own gameplay templates … we already have My Page").

Written before any page was drawn. Every page below follows a named reference; nothing is designed from scratch.
Mobbin flows were opened in headless Chromium (screens render without login); screenshots were only looked at and
are not in the repo. Inside the app, everything that already exists in the mini-program keeps its design
(club pages, stations, teams, the full publish editor) and is only extended.

| Page id | Follows | What is copied |
|---|---|---|
| member event detail (no new page) | **Mini-program 主题详情** `pages/topic/index` reached from `pages/club/detail` `goTopic` with `via=session` (prototype `topic-detail`, ref C23); host side stays `pages/club/topic-detail` (prototype `club-topic-detail`, owner's Figma ① 管理员视角 H3–H6) | Members keep the existing page unchanged. The only addition is one block in a **yellow dashed box tagged 「新增 · Bet 3」** below the hero: this session, who's going, add to calendar, check-in, find teammates, invite friends; after the event the photo wall. States `club-session` / `club-ended` on `topic-detail` show it. |
| `club-event` = invite landing only (opened from a shared link, possibly by a non-member) | **Partiful / Luma** invite links (partiful.com, lu.ma — "One link. Everyone's in.") | One screen, no scrolling at 402×874: cover, host club + "X invited you", title, time, place, faces + count, grey terms, **one white primary pill** (我去 / pay / waitlist / add to calendar / next event) and **one secondary 打开俱乐部** (club-detail visitor view). Reply works without the app (name + phone in cn, email in us). |
| `club-calendar` (subscribe to club calendar, upcoming list) | **Luma calendars** (lu.ma calendar pages) + **Apple Invites** | Club calendar header with a single **Subscribe** pill; upcoming events as date-tile rows (month/day tile left, title + time + place, RSVP state right). Subscribe sheet offers "Add to Apple Calendar (subscribe)" and "Follow in app" — Luma's two ways to subscribe. |
| `meetup-checkin` (check-in at the meetup + leader medal) | **Pokémon GO Campfire check-in** (gonintendo.com/contents/42035) | Check in at a community meetup → you get an event-only reward and an **in-game medal you level up by attending more meetups**. Copied: check-in is location-based at the meetup, the reward is a stamp ("attended in person"), medal with levels (bronze → silver → gold → platinum by meetups attended / hosted). |
| | **Strava / Apple Fitness award sheet** pattern (already used by the prototype's medal sheets) | Result as a full-screen cover with the stamp, then "Done". |
| `station-legend` + Local Legend row on `poi-detail` | **Strava Local Legend** (support.strava.com 15401751) | Rule copied exactly: **most visits in a rolling 90 days, regardless of speed**; visits older than 90 days drop out; only public check-ins count; **opt-out** ("Leave Local Legends") in … and in privacy settings; a station created recently shows "fewer than 90 days of data". Segment page → a "Local Legend" section naming the leader; tap → your efforts vs the legend ("you: 4 · legend: 9"), with a 90-day bar chart. Laurel badge next to the name. |
| `pickup-teams` (find teammates on a game) | **Pokémon GO Party Play** (pokemongohub.net party-play guide) | Host creates → gets a **code / QR to share with nearby players**; others **Join → scan QR or enter code**; host starts; party has a size cap (we use ≤ 4, the backend default) and **ends on its own** (Party Play ~1 h; ours dissolves when the game ends). Activity summary at the end. |
| | Existing `team-detail` / `team-join` (mini-program `pages/team/*`) | Seat circles with dashed open seats, 队长 badge, 公开招募 / 仅邀请, join / leave copy, "退队不会同步退票". |

## Pop-up type per page (A–F rule, `handoff/LANE-POPUPS-TALL.md`)

| Where | Pop-up | Type |
|---|---|---|
| Who's going list | list > 6 rows | D tall |
| Add to calendar | ≤ 6 choices about an action just started | B action sheet |
| Invite friends | iOS share sheet with 3:4 and 9:16 exports | D tall (share card + targets) |
| Subscribe calendar | two options + one-line explanation | C medium |
| Location permission for check-in / legend | system permission | A alert (system) |
| Check-in result + stamp | immersive result | E cover |
| Leave team / pay for a paid meetup | destructive confirm | A alert |
| Create pick-up team | short form (size stepper + one toggle) | C medium |
| Join by code | one-line input | C medium |
| Local Legend explainer + opt-out | short info | C medium; opt-out confirm A |

## Regions (`?region=cn|us`)

- Share targets: cn → 微信 / 朋友圈 / 小红书 / 抖音 / 存图; us → Messages / Instagram Stories / TikTok / WhatsApp / Save image. Both via the iOS share sheet, both export 3:4 and 9:16. **No reward for sharing.**
- Calendar: cn → iOS 日历 (订阅) / 下载 .ics; us → Apple Calendar / Google Calendar / Outlook / .ics.
- Paid meetups: cn → 微信支付 / 支付宝; us → Apple Pay / card (a real-world ticket, never IAP).
- Location consent: cn shows the PIPL separate-consent line for location history; us shows the plain iOS line.
