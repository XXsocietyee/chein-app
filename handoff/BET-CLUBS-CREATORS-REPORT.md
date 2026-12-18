# Bets 3 + 5 — club loop and creator mini-templates: report

Branch `proto/bets-clubs-creators` (from `origin/proto/popups-tall`). HTML prototype only, nothing native.
All new code is in `proto/pages/zz-bets-clubs/`. Shared files were touched in three places only:
nine `{kind:'new',status:'pending'}` entries in `proto/pages/core/00-review-status.js` (each with a `why`), the `topic-detail` and `team-create` entries,, English strings
added to `proto/i18n.js` (still one line, `window.__EN={...};`), and `proto/manifest.js` regenerated with
`build_manifest.py`. Outside my folder, `proto/pages/clubs-b/team.js` changed too (`team-create` sizes 2 / 3 / 4). `proto/dist`, `games/`, `inventory.json` and the mini-program were not touched.

The references for every page are in `proto/pages/zz-bets-clubs/REFERENCES.md`. It was written before any page,
along with the pop-up type for each place and the region notes.

## What was built

### Bet 3: club loop (review area 「俱乐部 · 聚会（新）」)

| Page | What it is | Reference |
|---|---|---|
| Member event detail (no new page) | Members keep the mini-program's 主题详情 (`pages/topic/index`, prototype `topic-detail`). In the mini-program, `pages/club/detail` `goTopic` sends non-managers there with `via=session`, and hosts go to `pages/club/topic-detail` (prototype `club-topic-detail`, from the owner's Figma ① frames). The only change is one block in a **yellow dashed box tagged 「新增 · Bet 3」** below the hero: this session, who's going, add to calendar, check-in, find teammates and invite friends, plus the photo wall after the event. It shows whenever `topic-detail` opens with `via=session`, and in the review states `club-session` and `club-ended`. | Mini-program `topic/index` (ref C23) |
| `club-event` = **invite landing only** | The page someone opens from a shared event link, who may not be a member. It's **one screen with no vertical scrolling at 402×874** (checked in all 7 states × zh/en × cn/us, with at least 52 pt to spare). It shows the cover, host club with "A-You invited you", title, time, place, faces with a count, a grey terms line, **one white primary pill** and **one secondary pill, 打开俱乐部** (the visitor view of `club-detail`). The primary pill is 我去 (reply form: name plus phone in cn or email in us, no app needed), 我去 · ¥39 (pays through 微信支付 / Apple Pay), 加入候补 when full, 加到日历 once replied, or 看俱乐部下一场 when ended or cancelled. The old member layout (three RSVP pills, host view, settings) was removed. | Partiful / Luma invite links |
| `club-calendar` | Club calendar with a Subscribe pill (webcal), upcoming date-tile rows with your RSVP state, and past events with photo counts. Tapping a session opens the member `topic-detail` (`via=session`). | Luma calendars, Apple Invites |
| `meetup-checkin` | Check-in within 200 m of the meeting point. Location is read once and no track is saved. Checking in gives the 亲临现场 / "Attended in person" stamp on a full-screen cover. The in-person medal has levels Bronze 1, Silver 10, Gold 25 and Platinum 50. The leader view shows who checked in, the leader medal (Bronze 3 / Silver 10 / Gold 30 events, each needing at least 3 check-ins) and a group code for people without signal. | Pokémon GO Campfire check-in, Strava / Fitness award sheet |
| `station-legend` + a row on `poi-detail` | 常客 / Local Legend: most visits in a rolling 90 days, at most one per day, speed doesn't matter. The station card shows a row "常客 · 小鹿 / 你：4 次 · 常客：9 次 · 近 90 天". The page shows bars and a 13-week chart, the board, the legend card QR, an optional merchant perk (the merchant pays, Chengyin takes nothing, the perk can't require sharing), a stronghold with less than 90 days of data, and a station with no legend yet. Opting out is in the … menu behind an alert. | Strava Local Legend |
| `pickup-teams` | Pick-up teams of 2–4 for one game (backend default max 4). You can only have one team per game, and only ticket holders can use it. There's a verified badge (已实名 in cn, 已验证 in us), and verification is needed only to join strangers; friends can join with a code. You can join, leave, or disband (leader), with an alert. Teams and their chat dissolve when the game ends. The page includes safety copy: meet in public, never send money or trade privately, report within 24 h. | Pokémon GO Party Play, existing `team-detail` / `team-join` |

### Bet 5: creators (review area 「创作者 · 迷你模板（新）」)

| Page | What it is | Reference |
|---|---|---|
| `mini-template` | A 4-step builder: Stops → Tasks → Details → Preview. Tap places on the map to add 3–5 stops (undo, reorder, remove). Each stop is a question, a photo task or a scan, edited in a tall sheet. Details are title, cover, difficulty, city and an "allow forks" toggle. Preview has a full-screen trial play. Publish goes to review, with an "under review" timeline and a "not approved, edit and resubmit" state. It also opens pre-filled from a walk or a fork. The full editor (`publish-topic`) stays as the advanced path, linked from the … menu and from a footer card. | komoot, AllTrails, Placify route builders; Geocaching Adventure Lab |
| `walk-record` | Walk to record. A separate location-history consent sheet comes first (with the PIPL separate-consent line in cn). Then record, pause and "drop a stop here", and finish with tiles and the dropped stops. "Make a mini template" opens `mini-template` (from-walk). Deleting the track goes through an alert. The don't-agree state is covered. | Pokémon GO Routes "Make a Route", komoot Record |
| `template-fork` | "Use this template · make my city's version" (Fork to my city). It shows the "based on @author" chain, "running in 6 cities" with who made each, a city picker sheet, the original vs your copy, and a "forks are off" state. Forks copy the structure and text, never the author's photos, merchant deals or income, and they're reviewed too. | Mario Maker course IDs, Roblox uncopylocked places, Pokémon GO Routes credit |
| `creator-page` | Creator page with a stat strip (played / done / cities / forks), three make buttons (Mini template, Walk to record, Full editor) and the tabs My templates / Forked from me with review states. There's also a new-creator state. | Mario Maker maker profile, Roblox creator dashboard, komoot profile |

## Rework after the owner's question (why does club-event exist?)

- **Member view:** `club-event` was not in Figma or the mini-program, so members no longer get it. They keep the mini-program's event page (`topic/index`), and the bet-3 additions sit inside one clearly marked 「新增」 box.
- **What's new:** only the invite landing (`club-event`), rebuilt as a single non-scrolling screen.
- **Review panel:** every new page shows a yellow dashed **NEW · why** box under the review note. It names the approved bet (Bet 3 · club loop or Bet 5 · creators) and says whether the page adds to or replaces a mini-program page. None replaces one: `topic-detail` gets an added block, `poi-detail` an added row, and the full editor stays.
- **Team size:** `team-create` now offers 2 / 3 / 4 (backend default max 4; it offered up to 6). The nearby "3/5" team is now "3/4", and `pickup-teams` is capped at 4.

## Pop-ups (A–F rule)

| Type | Where |
|---|---|
| A alert | Pay for a paid meetup, leave or disband a team, delete the track, opt out of Local Legends, check in, verify before joining strangers |
| B action sheet | Add to calendar, the … menus (≤ 6 rows) |
| C medium | Subscribe calendar, legend rules, legend card, create team, join code, team share, location-history consent |
| D tall | Who's-going list, link reply form, share sheet (3:4 / 9:16), merchant perk form, stop editor, fork city picker |
| E cover | Check-in stamp, trial play, verification (reuses `__glassVerify`) |
| F push | Calendar, check-in, legend, teams, builder, walk, fork, creator page |

Primary actions use the white pill and the grey terms line sits above it. There are no UI sounds. Every share sheet says sharing earns nothing.

## Regions (`?region=cn|us`; in English the default is `us`)

- **Share targets:** cn has 微信 / 朋友圈 / 小红书 / 抖音 / 存图; us has Messages / Instagram / TikTok / WhatsApp / save image. Both export 3:4 and 9:16.
- **Calendars:** cn has iOS 日历 / subscribe / .ics; us has Apple / Google / Outlook / subscribe.
- **Paid meetups:** 微信支付 in cn, Apple Pay in us. Both are real-world tickets, never IAP.
- **Link reply:** asks for 手机号 in cn and email in us.
- **Verification:** 实名 in cn, ID check in us.
- **Location consent:** the PIPL line appears only in cn.
- **Switching:** the review panel has a region switch under the language switch.

## Guardrails checked

- **Sharing:** never rewarded, and perks can't require sharing.
- **Teams:** capped at 4, the backend default (the stepper stops at 4; `team-create` offers 2–4).
- **Location history:** has its own consent and can be deleted. Check-in reads location once and saves nothing.
- **Medals and stamps:** earned only, can't be transferred or traded.
- **Paid items and AI:** no loot boxes, no all-access passes, no digital unlocks, no AI.

## Checks done

- **Syntax:** `node -e` `vm.Script` passes on every file in `proto/pages/zz-bets-clubs/`, plus `00-review-status.js` and `i18n.js`.
- **Screenshots:** served `proto/` on 127.0.0.1:8852 and took headless Chromium shots at 402×874 (2×). That covered every page in every state and every sheet in zh / cn and en / us, plus en / cn spot checks. No page errors or console errors.
- **English coverage:** rendered every state and sheet in zh in both regions and ran each text node through the prototype's own `tr()`. After the fixes no Chinese is left except deliberate single-glyph seals (印). The dialog, toast and placeholder strings in the source were checked the same way.

## Review URLs

Base: `http://127.0.0.1:8852/` (serve `proto/`). Add `&lang=en` before `#` for English.

- `index.html?phone&v=bc1219#/club-event?state=normal&region=cn` (invite landing; also `going`, `paid`, `full`, `ended`, `cancelled`, `error`)
- `index.html?phone&v=bc1219#/club-event?state=paid&region=us`
- `index.html?phone&v=bc1219#/topic-detail?state=club-session&region=cn` (member view, scroll to the 「新增 · Bet 3」 box)
- `index.html?phone&v=bc1219#/topic-detail?state=club-ended&region=cn` (member view after the event, photo wall)
- `index.html?phone&v=bc1219#/team-create?state=normal&region=cn` (tap 叫上队友: 2 / 3 / 4)
- `index.html?phone&v=bc1219#/club-calendar?state=normal&region=cn` (also `subscribed`, `empty`, `loading`)
- `index.html?phone&v=bc1219#/meetup-checkin?state=near&region=cn` (tap 签到 for the stamp; also `normal`, `checked`, `early`, `no-location`, `no-app`)
- `index.html?phone&v=bc1219#/meetup-checkin?state=leader&region=cn`
- `index.html?phone&v=bc1219#/station-legend?state=normal&region=cn` (also `legend`, `merchant`, `place`, `new`, `none`, `opted-out`)
- `index.html?phone&v=bc1219#/poi-detail?state=normal&region=cn` (Local Legend row above 店铺相册)
- `index.html?phone&v=bc1219#/pickup-teams?state=normal&region=cn` (also `unverified`, `joined`, `leader`, `all-full`, `ended`, `no-ticket`)
- `index.html?phone&v=bc1219#/mini-template?state=normal&region=cn` (also `stops`, `tasks`, `info`, `preview`, `submitted`, `rejected`, `from-walk`, `from-fork`)
- `index.html?phone&v=bc1219#/walk-record?state=normal&region=cn` (also `recording`, `paused`, `finished`, `no-consent`)
- `index.html?phone&v=bc1219#/template-fork?state=normal&region=cn` (also `forked`, `no-fork`, `own`, `copy`)
- `index.html?phone&v=bc1219#/creator-page?state=normal&region=cn` (also `new`, `loading`)
- English examples: `index.html?phone&lang=en&v=bc1219#/club-event?state=normal&region=us` and `index.html?phone&lang=en&v=bc1219#/walk-record?state=normal&region=cn` (PIPL consent in English)

## Open questions for the owner

1. **Team size (fixed):** `team-create` now caps teams at 4, the backend default. Should the bet-3 pick-up teams also stay at 4, or should the backend allow 5 for them?
2. **Medium-sheet checkmark:** medium sheets with an `<h4>` title get the framework's blue ✓ (`ios-sh` / `ios-ok`) next to the ×, so some sheets show both ✓ and a white primary pill. Keep it as the standard, or hide ✓ when the sheet already has a primary pill?
3. **Local Legend perk:** is the merchant perk in v1? If so, who approves perks, and can a legend redeem only once a month (as drawn)?
4. **Verification provider:** which provider do we use per region (cn 实名, us ID check), and is one check enough for all pick-up teams?
5. **Entry points:** the member path now reaches the 新增 block on `topic-detail` through `via=session`. Should `club-detail` also get a marked entry to `club-calendar`, and `topic-detail` one to `template-fork`? I didn't add them, to avoid restyling existing pages.
6. **Station card change:** the Local Legend row on `poi-detail` is added by wrapping its render and inserting before the 店铺相册 block. If `poi-detail` changes upstream, that hook string has to match.
7. **Leader medal rule:** an event counts as "led" with at least 3 check-ins. Is that threshold right?

8. **Invite link for members:** when a club member opens a shared link, should it skip the landing and go straight to `topic-detail` (`via=session`)? That's how it's described here, but it isn't drawn as its own state.
