# Passport 2.0 + recaps (bets 1 and 4): lane report

Branch `proto/bets-passport-recaps`, based on `origin/proto/popups-tall`. This phase is the HTML prototype only:
`proto/pages/bets-passport/` plus the review registry and `i18n.js`. No native code was written. Production and
`proto/dist` were not touched.

**Outcome:** 7 new pages are built from named references, with 55 states in total, 6 sheets and 1 alert. Every
page works in zh and en and in both regions (`?region=cn|us`). All are registered as `新 · 待审` in the review
panel. Two existing pages now link to the new ones: 收集册 · 邮票 (`p3-stamp-album`) and 月度回顾
(`tools-monthly-recap`). The existing play finish screen also gets a "看故事回顾" button.

## References

The per-page mapping is in `proto/pages/bets-passport/REFERENCES.md`. How each reference was opened:
- **Read in full:** the Beijing metro stamp article and the Pikmin wiki (Postcard tiers, Lifelog / Weekly Lookback).
- **Mobbin flows** (Me+, Imprint, Vestiaire, Spotify Stories, Letterboxd): these load only their titles without a
  login. I used each app's well-known public pattern and wrote down exactly what was copied, so you can check it
  against the Mobbin screens.
- **Fast Company Retro article:** timed out twice. I used Retro's public weekly-album model.

## Pages

| Page | Type (A–F rule) | Follows | States |
|---|---|---|---|
| `passport-sets` 季节印章 | F push | Apple Fitness awards, Me+ badge grid | normal, loading, empty, error, signed-out |
| `stamp-set` 冬季·老城 | F push, with a D tall stamp sheet | Vestiaire progress, Fitness award detail, Beijing metro stamp book | normal, complete, complete-hidden, ended, signed-out, loading, sheet-base, sheet-merchant, sheet-empty, sheet-hidden, sheet-hidden-found |
| `stamp-earn` 盖章 | E full-screen cover | metro station counter, `onb-stamp` press | locating, normal, scan, earned, merchant, far, already, bad-code, loc-denied |
| `set-reward` 集齐奖励 | F push, with an A claim alert | Pikmin postcard tiers, metro limited book | normal, claim-gold, locked, claimed, picked-up, sold-out, expired |
| `game-recap` 本局回顾 | E story cover, 6 pages × 5 s = 30 s | Spotify Wrapped stories | normal (route), stations, stamps, photos, numbers, persona |
| `crew-diary` 本周城市日记 | F push | Retro weekly album, Pikmin Lifelog weekday bar + weekly lookback | normal (club), friends, empty, not-sharing, loading, signed-out |
| `year-review` 2026 城市年报 | E story cover, 9 pages | Spotify Wrapped, Letterboxd YIR, Strava Year in Sport | normal (intro), distance, fog, stations, stamps, clubs, firsts, persona, summary, few, not-ready |

The shared sheets are:
- **`bp-share`** (C): a preview card with a 9:16 / 3:4 switch, then the region's share targets, then Save Image and
  Copy Link.
- **`bp-consent`** (C): footprint sharing on/off, with "删除我的位置记录" behind an A confirm.
- **`bp-rules`** (C): the fair-play rules.
- **`bp-plate-help`** (C): what to do when you can't find the station plate code.

**How the guardrails are covered:**
- **Fairness:** "基础印章永远免费" appears on every set surface and in the earn flow. A set completes on base stamps
  only. The merchant colour version (unlocked by any purchase, redeemed in store) is labelled a keepsake that
  never counts. Gold vs white reward depends only on finding the hidden stamp, never on spending.
- **Rewards:** free, one per person, can't be traded, can be gifted. No IAP, no paid stamps, no loot boxes, no
  all-access pass.
- **Sharing:** always the system share sheet, with no reward for sharing.
- **Teams:** the friend squad has 4 people, within the ≤5 limit.
- **Location history:** it has its own consent and a delete. The diary shows stations and chosen photos only, and
  images hide 150 m around your start and end.
- **Region switch:**
  - `cn` shows 微信 / 朋友圈 / 小红书 / 抖音 / 信息, plus the 审图号 on map images and the PIPL 单独同意 line.
  - `us` shows Messages / Instagram / TikTok / WhatsApp / Mail, without those two China-only lines.
- **Motion:** stamp press, merchant colour flip, ring fill, story bars and route trace all respect
  `prefers-reduced-motion`.

## Review URLs

Serve with `python3 -m http.server 8851 --bind 127.0.0.1 --directory proto`, then open
`http://127.0.0.1:8851/` plus:

- `index.html?phone&v=bp1#/passport-sets?state=normal&region=cn`
- `index.html?phone&v=bp1#/stamp-set?state=normal&region=cn`
- `index.html?phone&v=bp1#/stamp-set?state=sheet-merchant&region=cn` (merchant version unlocked)
- `index.html?phone&v=bp1#/stamp-set?state=sheet-base&region=cn` (merchant version locked)
- `index.html?phone&v=bp1#/stamp-set?state=sheet-hidden&region=cn`
- `index.html?phone&v=bp1#/stamp-set?state=complete-hidden&region=cn`
- `index.html?phone&v=bp1#/stamp-earn?state=locating&region=cn` (it advances to "at the station" by itself, then tap 扫站牌码)
- `index.html?phone&v=bp1#/stamp-earn?state=merchant&region=cn`
- `index.html?phone&v=bp1#/set-reward?state=normal&region=cn` (tap 免费领取 for the claim alert)
- `index.html?phone&v=bp1#/set-reward?state=claimed&region=cn`
- `index.html?phone&v=bp1#/set-reward?state=sold-out&region=cn`
- `index.html?phone&v=bp1#/game-recap?state=normal&region=cn`
- `index.html?phone&v=bp1#/game-recap?state=persona&region=us&lang=en`
- `index.html?phone&v=bp1#/crew-diary?state=normal&region=cn`
- `index.html?phone&v=bp1#/crew-diary?state=not-sharing&region=cn`
- `index.html?phone&v=bp1#/year-review?state=normal&region=cn`
- `index.html?phone&v=bp1&lang=en#/year-review?state=summary&region=us`

Every state is also listed in the review panel on the left, under 待你审核.

## Checks

- **Syntax:** `node -e` vm.Script passes on every edited JS file (`_shared.js`, `passport.js`, `recaps.js`,
  `00-review-status.js`, `i18n.js`). `build_manifest.py` was re-run (121 modules).
- **Screenshots:** every page × state, plus the sheets, the claim alert and the two entry points, in zh (region
  cn) and en (region us). That is 62 each, at 402 × 874 @2x, using headless Chrome driven in real time over
  DevTools (virtual-time mode never shows sheets). They are saved in `handoff/bets-passport-recaps-shots/{zh,en}/`
  as JPG. No page errors were reported.
- **English:** a DOM scan of every en state finds no untranslated Chinese except the seal glyphs (`translate="no"`,
  by design). 347 keys were added to `i18n.js`, only new ones, with no existing key changed. Share target names
  come from the page in both languages, because the global key `信息` means "Info".

## Open questions for the owner

1. **US city content:** the sets and recaps use Shanghai data in both regions, and only the platform rules switch.
   Should `?region=us` show a US city set (for example a New York winter set) in the prototype?
2. **Footprint sharing default:** the prototype defaults it to on so the diary has content. Given PIPL and the
   consent rule, I recommend opt-in (off until the member turns it on). Please confirm.
3. **Merchant colour version:** it is unlocked by "any purchase". Should there be a minimum amount, or a cap (for
   example one colour version per merchant per season), so it can't feel like paying for stamps?
4. **Physical rewards:** 500 numbered pins per set, a 14-day hold, and pickup at 3 partner merchants. Who funds and
   stocks them? Is gifting allowed for the physical item, or only before pickup?
5. **Hidden stamp trigger:** "下雪的夜里" needs weather plus time-of-day rules on the server. Is that acceptable, or
   should hidden stamps use fixed time windows only?
6. **Recap copy:** the city personality labels (弄堂考古家, 夜行收藏家) need a full label set with rules. The year
   review currently says it is ready on 12月28日. Please confirm both.
7. **Share sheet height:** in the prototype the share sheet opens at the medium detent, so its last row is below
   the fold, as on iOS. The native build should use the system `UIActivityViewController`, with our 9:16 / 3:4
   preview as its header.
