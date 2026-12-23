# Passport 2.0 + recaps — references per page

Lane brief: `handoff/BET-PASSPORT-RECAPS.md` (bets 1 and 4). Every page below follows a named reference. Nothing
is designed from scratch.

**How each reference was opened (2026-12-18):**
- **Read in full:** the Beijing metro article (bjd.com.cn) and the Pikmin wiki (Postcard, Pikmin Bloom interface).
- **Mobbin flows:** they load only their titles without a login ("Me+ iOS Achievement badges Flow", "Spotify iOS
  Stories Flow", and so on), so the screens themselves could not be viewed. For those I copy the app's public,
  well-known pattern named in the flow title, and I list exactly what I copy so the owner can check it against
  the Mobbin screens.
- **Fast Company Retro article:** timed out twice. Retro's weekly album model is used from the app's public
  description.

The existing mini-program and prototype pages stay the base (common rule 6):
- `onb-stamp` supplies the red ink seal (`#C8102E`, Songti glyph, inset paper ring).
- `p3-stamp-album` and the roam passport tiles are where the new sets attach.
- `P.replay` (`gameplay/zz-replay.js`) supplies the route trace drawing.

## Bet 1 — fair stamp passport

| Page id | Follows | What is copied |
|---|---|---|
| `passport-sets` (季节印章 list) | **Apple Fitness → Awards** (system look); **Me+ achievement badges grid** | Sections by kind: 限时 / 常驻 / 已结束 (Fitness splits Limited Edition, Monthly Challenges, Workouts). Each set is a big card with a **progress ring** and "9 / 12". Earned items in colour, unearned as grey outlines, like Fitness. Me+: a 3-column badge grid with the name under each badge and a count in the section header. |
| `stamp-set` (one set, e.g. 冬季·老城) | **Vestiaire badge progress**; **Apple Fitness award detail**; **Beijing metro stamp book** (bjd 2024-08-16) | Vestiaire: a progress bar with the "next step" line under it ("还差 3 枚"), and the reward card shown before it is earned. Fitness: a big ring at the top, then a grid where earned = colour and unearned = grey silhouette. The **hidden variant** is shown as a silhouette with "?", like an unearned Fitness award. Metro book: one stamp per station, the station name printed under it, and a fixed event window (the 8 号线 event ran 10:00–17:00 at 6 stations). Copied as "6 站 · 12月1日 – 2月28日" plus the per-station plate. |
| `stamp-detail` sheet (tall, D) | **Apple Fitness award detail sheet**; **Imprint badges** | Fitness: large artwork, name, "earned on <date>", and how it was earned in one line. Imprint: a badge card plus a "what this means" paragraph and a **share** action that exports a card. Ours adds two state rows: base (free) and merchant colour version. |
| `stamp-earn` (cover, E) | **Beijing metro stamp counter** (queue at the station → stamp); **onb-stamp** hold-to-stamp | Metro: you must be physically at the station, and the stamp is the station's own design. Ours checks GPS first, then you scan the code on the station plate. That replaces the counter queue the article describes ("第一批参与印章打卡的乘客已经在站厅排队等待"), and the free stamp lands with the `onb-stamp` press animation. |
| merchant colour version (in `stamp-detail` + `stamp-earn?state=merchant`) | **Pikmin Bloom postcard tiers** (pikminwiki /Postcard: "The background color of a postcard depends on how it was obtained") | The same artwork with a different background by **how** it was obtained: base red ink (free, at the station) or the merchant's colour (any purchase at that merchant, 到店核销). Fairness rule: only the base counts toward the set. |
| `set-reward` (numbered pin / postcard claim, push F) | **Pikmin Bloom postcard tiers** (white → gold by result); **Beijing metro limited stamp book** (limited quantity, pick up on site) | Pikmin: the reward tier depends on **how** the set was completed (白卡 = 12 base stamps, 金卡 = 12 + the hidden stamp), never on spending. Metro: a limited run collected in person. Copied as "#123 / 500", a pickup code, the partner merchant's address and hours, and a sold-out state. |

Fairness copy on every set surface: **"基础印章永远免费"** (owner-approved). Merchant colour versions are keepsakes
and never count toward completion. No paid stamps, no loot boxes, no trading (rewards are gift-only at most).

## Bet 4 — recaps

| Page id | Follows | What is copied |
|---|---|---|
| `game-recap` (per game, cover E) | **Spotify Wrapped Stories** (Mobbin "Spotify iOS Stories") | Segmented progress bars at the top, about 5 s per page, tap right for next and left for back, hold to pause, × top-right. Big type with one fact per page. The last page is a share card with **9:16 / 3:4** export. 6 pages ≈ 30 s (brief: 15–30 s). The route page reuses `P.replay`'s trace. |
| `crew-diary` (本周城市日记) | **Retro** weekly album (Fast Company 2025); **Pikmin Bloom Lifelog / Weekly Lookback** (pikminwiki interface: "a bar at the top… allows days to be selected… The map displays photos places, and where the player walked") | Retro: one album per group per week (it resets on Sunday), photos only from that week, every member's face on the cover row. Pikmin: a weekday bar (一 … 日) to pick a day, the day's walk and photos on a map strip, and a weekly lookback summary card (steps → our fog % gained and new stamps). |
| `year-review` (年报) | **Spotify Wrapped** (story sequence); **Letterboxd Year in Review** (Mobbin); **Strava Year in Sport** (web) | Spotify: the intro tap-to-begin, a stories engine, a personality page ("your listening personality" → our "城市人格"), and a share card per page plus a final summary card. Letterboxd: stat pages (total, top-5 list with ranks) and a **"firsts"** list. Strava: total distance with an everyday comparison, and the top month as a bar row. Copied as fog % per district (bars), top stations, distance, and replay. |
| share sheet `bp-share` (C) | **iOS share sheet** (system) | The preview card on top with a 9:16 / 3:4 segmented control, then the app row and the action rows. Region switch: China shows 微信 / 朋友圈 / 小红书 / 抖音, the US shows Messages / Instagram / TikTok / WhatsApp. No reward for sharing anywhere. |
| location consent sheet `bp-consent` (C) | **iOS privacy sheet** (Find My / Fitness sharing) | A one-purpose toggle, a plain explanation, and a red "删除我的位置记录" row with a centred confirm (A). China (`?region=cn`) adds the PIPL 单独同意 line. |
