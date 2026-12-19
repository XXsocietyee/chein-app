# Bet 2 · Scan-to-collectible AR stations — report (12-18)

Branch `proto/bets-scan-collectible` (based on `origin/proto/ar-3d-import`). This is an HTML prototype only: no Swift,
no xcodebuild, nothing touched in production. All six pages are new and registered as
`{kind:'new', status:'pending', date:'12-18'}`, so they wait for the owner's review.

## What changed

| File | Change |
| --- | --- |
| `proto/pages/scan-collectible/REFERENCES.md` | Written first. For each page and state, it names the reference followed and what was copied. |
| `proto/pages/scan-collectible/00-shared.js` | Sticker art (flat SVG stand-ins with a CapWords die-cut outline, plus a solid silhouette for items not found yet), lane data (12 Shanghai collectibles), the `?region=cn\|us` switch, the iOS share sheet `sc-share`, the location-history consent `sc-consent`, and the map-app action sheet |
| `proto/pages/scan-collectible/merchant.js` | `sc-merchant-home`, `sc-make`; sheets `scm-stats`, `scm-rarity`, `scm-rules`, `scm-fromapp` |
| `proto/pages/scan-collectible/player.js` | `sc-find`, `sc-collection`, `sc-item`; sheets `scp-story`, `scp-help`, `scp-about` |
| `proto/pages/scan-collectible/clip.js` | `sc-clip` (9:16 clip + 3:4 card) |
| `proto/pages/core/00-review-status.js` | 6 pages registered as pending |
| `proto/manifest.js` | Regenerated (`python3 build_manifest.py`) |
| `proto/i18n.js` | 289 English strings appended; existing keys not overwritten |
| `handoff/shots/bet-scan-collectible/` | Contact sheets of every state and sheet, in zh and en |

Checks run:
- `node vm.Script` syntax check on every edited JS file. All pass.
- Headless Chrome screenshots at 430 pt of 56 page states and sheets, in zh and in `lang=en`.
- English mode leaves no Chinese text in this lane. The only exception is the shared framework glyph 印, which every page has, plus the 收 seal, kept on purpose as a stamp glyph.
- No console errors.

## Native decisions mirrored (from `cursor/ar-creator`)

- USDZ is the app format; an imported GLB is converted, and the UI shows "已从 GLB 转成 USDZ".
- In-app Object Capture works on LiDAR iPhones only; `sc-make?state=no-lidar` offers import only.
- Warn at 10 万 faces or 2048 px textures (`heavy`). Block at 30 万 faces, 4096 px or 50 MB (`blocked`, with 下一步 disabled).
- AI image-to-3D models aren't accepted in v1.

These numbers replace the 10 MB / GLB-only limits in the earlier `station-reveal` how-to sheet. That sheet should be aligned when native lands; see open question 1.

## Review URLs

Serve `proto/` on the lane port: `cd proto && python3 -m http.server 8853 --bind 127.0.0.1`.
- Add `&lang=en` after `?phone` to see English.
- Use a new `v=` value on each load so you don't get a cached page.
- `&region=cn|us` changes:
  - the share-sheet apps;
  - the map apps;
  - the consent's legal line;
  - the WeChat Moments tip under the clip.

The default region is cn in Chinese and us in English.

### Merchant

| Page | URL |
| --- | --- |
| Merchant home, collectible row | `http://127.0.0.1:8853/index.html?phone&v=1#/sc-merchant-home?state=none` (also `review`, `rejected`, `live`, `paused`; tap the live row for the stats sheet) |
| Make a collectible: intro | `http://127.0.0.1:8853/index.html?phone&v=1#/sc-make?state=intro` |
| … no LiDAR | `#/sc-make?state=no-lidar` |
| … scan | `#/sc-make?state=ready` → `capturing` (auto) → `flip` → `processing` (auto) → `details`; also `low-light`, `process-error` |
| … import | `#/sc-make?state=import`, `heavy`, `blocked` |
| … name, story, rarity, where | `#/sc-make?state=details` (稀有度 opens the C picker; 限时 adds dates, 隐藏款 adds a condition), `rejected` |
| … AR preview → submit | `#/sc-make?state=preview` → `submitted` |

### Player

| Page | URL |
| --- | --- |
| Find in AR at the shop | `http://127.0.0.1:8853/index.html?phone&v=1#/sc-find?state=coaching&region=cn` → `placed` → 收下 → consent sheet → `collected` |
| … other states | `#/sc-find?state=low-light`, `object` (drag to turn), `consent`, `hidden` (hidden variant found), `already`, `not-here`, `ended` |
| … US consent wording | `#/sc-find?state=consent&region=us` |
| My city collection | `#/sc-collection?state=normal` (district chips filter live), `district`, `empty`, `loading`, `error`, `signed-out` |
| Item detail | `#/sc-item?state=normal`, `hidden`, `limited`, `locked`, `locked-hidden`; the … menu has 删除找到记录 |
| Reveal clip | `#/sc-clip?state=making` → `video` (tap a storyboard shot to jump to it; pause/play) · `card`; 分享 opens the share sheet. Compare `&region=cn` and `&region=us` |

## Pop-up rules A–F

| Pop-up | Type |
| --- | --- |
| Rarity picker, location consent, merchant stats, story, help, "What are collectibles?", import from a scanning app, share sheet | C |
| 收藏品怎么运作 (merchant rules) | D tall sheet with a pinned dock |
| 导入已有模型, map apps, … on the stats sheet, … on item detail, 什么时候出现, city picker | B |
| 下架这个收藏品？, 删除这条找到记录？ | A |
| Make flow, AR find, reveal clip | E (full-screen; × only, no tab bar) |
| Collection → item detail | F push |

## Guardrails in the UI

- **Non-tradable.**
  - "不能买卖或转让" appears on the collection, the item detail, the merchant intro, the rules sheet and the stats sheet.
  - The stats sheet says there's no sales data because nothing is sold.
  - There's no gift button; see open question 3.
- **No paid loot boxes.**
  - 隐藏款 appears when a condition is met (for example after 8 p.m. or on Fridays), not by a random draw.
  - The rarity picker and the rules sheet both say there are no paid draws and no paying for better odds.
- **No reward for sharing.**
  - The share sheet and the clip offer nothing in return.
  - The share sheet is the system one, with region-specific apps.
- **Location history.**
  - It has its own consent before the first collect. "只收下，不记地点" still lets the player collect.
  - The cn region shows a PIPL separate-consent line.
  - Each find record can be deleted from item detail, and the consent points to the 设置 path where the whole history can be deleted.
- **No WeChat-only path.**
  - Sharing goes through the iOS share sheet.
  - The cn region adds a tip for Moments (save first), because WeChat can't take a video into Moments from the share sheet.
- **No IAP and no payments** anywhere in this lane.
- **AI is off.**

## Open questions for the owner

1. **Align the older station how-to.** `station-reveal`'s how-to sheet (previous lane) still says GLB only and 10 MB. Should it switch to the native numbers used here (USDZ, warn at 10 万 / 2048, block at 30 万 / 4096 / 50 MB)?
2. **Merchant price.** Is making a collectible free for merchants in v1, or part of a paid merchant plan? Nothing is charged in the prototype.
3. **Gifting.** The brief allows "gift-only at most". Should players be able to gift a duplicate or the item itself to a friend? If so, does the recipient count as having found it? Currently there's no gift at all.
4. **Hidden-variant conditions.** The prototype uses fixed conditions (after 8 p.m., rainy days, Fridays, shop events). Is any randomness acceptable if it's free (for example a 1-in-10 chance per visit)? I left it out to stay clear of loot-box rules.
5. **"In the shop" check.** Is it a one-time GPS geofence, a QR or NFC tag at the counter, or both? The prototype says "只确认一次你在店里". A counter code would be fairer indoors, where GPS drifts.
6. **Multiple items per shop and other locations.** v1 is "只在本店" with one signature item. Should chains get one item across all branches, or one per branch?
7. **Entry points.** The player collection is a new page. Should it be a fifth deck in the existing 收藏册 (`collection-book`), or a row on 我的? I didn't touch `collection-book` (mini-program design).
8. **Clip export.** Is the reveal clip rendered on the device (ReplayKit / AVFoundation from the AR session), or assembled from the model and a shop photo? The storyboard works either way. Should the clip carry a small "城瘾 Chein" end-card wordmark (it does now)?
9. **The 收 seal in English.** The stamp keeps the 收 glyph in English mode, like the other seals. Is that fine, or should US users see an English stamp?
10. **Review SLA wording.** "通常 1 个工作日" is a placeholder.
