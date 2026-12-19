# Native v4 · passport lane (季节印章 redesign) — 12-19

Brief: `handoff/NATIVE-V4-BRIEFS.md` § passport. Branch `native/v4-passport` from `origin/native/v4-1219`; draft PR into
`native/v4-1219`. Design source: `origin/proto/integrated-1218` → `proto/pages/bets-passport/{passport,_shared}.js` and
report § “12-19 · owner review feedback” item 3 (seasonal stamps redesigned with the mini-program badge art).

**Gate:** every new page and entry is behind `CheinFeature.v4Review1219` (`CheinUI/Sources/CheinRoute/CheinFeature.swift`),
ON in Debug, OFF in Release. In Release the four page ids are not even in the L04 catalogue and both 季节印章 tiles are
gone, so Release is unchanged. (Other v4 lanes add the same flag; if two branches both create `CheinFeature.swift`,
keep one copy — the content is the same one-flag enum.)

## Pages / states built (prototype page id → native)

| Prototype | Native | States | Presentation |
|---|---|---|---|
| `passport-sets` 季节印章 | `SeasonSetsPage` (`L04Passport/SeasonSetsPage.swift`) | normal, loading, empty, error, signed-out (+ `unavailable` in Release / no backend) | F push. Dark radial ground; season header = the book's enamel pin (176 pt, red glow), 本季限定 · 上海, 冬季·老城, 还剩 72 天 chip + dates, thin bar 9 / 12, 再盖 3 枚…; 最近盖到 row of 92 pt pins (newest first, sideways scroll); 印章册 chips 全部 / 限时 / 常驻 / 已结束 with counts; each book = one 118 pt pin with n/total (已集齐 in gold) on the pin, ended books dim, not-started = line-art silhouette; 含隐藏款 tag; fair-play line → 公平规则 C sheet; foot note. Guest: every book a silhouette + 登录. Empty: “?” pin + 开启上新提醒. ⓘ in the bar opens 公平规则. |
| `stamp-set` 冬季·老城 | `StampSetPage` (`StampSetPage.swift`) | normal, complete, complete-hidden, ended, signed-out, loading, sheet-base, sheet-merchant, sheet-empty, sheet-hidden, sheet-hidden-found | F push. Big count n / 12, time-left chip, bar, 还差 n 枚 · 下一站 …; reward row with the numbered pin (可领取 in gold when complete) → set-reward; chips 全部 / 已盖 / 未盖; 12 pins on a 3-column staggered honeycomb (middle column 42 pt lower; flat grid when filtered), earned lit, not-yet line art, gold corner dot = merchant colour version not yet unlocked; 隐藏款 row (“?” line art + clue, or 幻彩 pin when found); share in the bar. |
| stamp detail (sheet inside `stamp-set`) | `L04StampDetailSheet` | base / merchant / empty / hidden / hidden-found | **D tall sheet** (`CheinTallSheet`: large title, round ×, share as the round lead button, pinned dock). Base + merchant pins side by side when the stop has a merchant version; earned time + “站 · 定位 + 扫站牌码 · 免费 · 全城 n 人盖到” or 还没盖; 商家彩色版 row (已解锁 / 未解锁 + 看看这家店 → poi-detail); 同一册的其他印章 row. Dock: 分享图片 + 在地图上看 (earned) / 去<站> (not yet → stamp-earn cover) / 知道了 (hidden not found). |
| `stamp-earn` 盖章 | `StampEarnCover` (`StampEarnCover.swift`) | locating, normal, scan, earned, merchant, far, already, bad-code, loc-denied | **E full-screen cover** from the detail sheet's 去<站> (and its own page id for review links). Dark map with the station pin and the blue location dot (pulses while locating; 审图号 in zh), camera viewfinder with scan line, press-in pin on 盖好了 (`.success` haptic), base → merchant flip on 商家彩色版已解锁. 去设置开启 = A alert → system Settings; 找不到站牌码 = C sheet. Explicit × only. |
| `set-reward` 集齐奖励 | `SetRewardPage` (`SetRewardPage.swift`) | normal, claim-gold, locked, claimed, picked-up, sold-out, expired | F push. Numbered pin #378 / 500 (or the postcard via the 珐琅徽章 / 明信片 segmented control), white / gold card row, stock bar, 选一家店自取 radio list, dock = grey terms + white 免费领取 #378 → **A alert** 领取 #378 / 500？ → pickup pass (QR + 取件码 739 201, shop, hours); 导航到店 toast, 换一家店领取 = **B action sheet**, 转赠给好友 = A alert → follow-list, 放弃领取 = destructive A alert. Sold-out / expired: grey pin, 下一季开始时提醒我 toggle, 看看其他印章册. |
| 3:4 share image | `L04SeasonShareSheet` (`L04SeasonShare.swift`) | — | **C sheet**: the 3:4 paper card (pin, 城瘾 · 季节印章, serif title, 城瘾 Chein) rendered with `ImageRenderer` at 1080 × 1440, shared through the system `ShareLink` (WeChat / Moments / RED / Messages / Save Image are the system's own targets). **No 9:16, no recap video** (owner 12-19). Note 图片不显示起点和终点附近 150 米。 |
| roam passport tab | `L01Roam.swift` pane + `PassportPage` (`roam-passport`) | — | First tile of the passport row = **季节印章** (the 冬季·老城 set pin on the white box) → `passport-sets`, in both the 漫游 → 漫游护照 pane (`L01Fixtures.passportTiles`) and the pushed 漫游护照 page (`PassportTile.deck`). Guests can open it (the page has its own signed-out state). |

Art: the 46 badge WebPs (~960 KB) are copied unchanged from `proto/assets/badges/` into
`CheinUI/Sources/CheinAssets/assets/badges/` (rendered by the prototype's `build-badges.js` with the mini-program's
`badge-wall/index/enamel-pin.js` renderer; sources and licence in the prototype's `assets/badges/SOURCES.md`). `L04Pin`
picks the file; `L04PinArt` maps kind → path. Nothing else needs exporting for the sample. **For live data**, the server
must send a pin key per book / stamp (or an image URL); the 12 stamp glyphs (place initial in a ring) and plate colours
are the prototype's choice and still need the owner's sign-off (prototype report “Not verified / open”).

Copy: zh from the prototype, en from `proto/i18n.js` (the `en.json` extraction of every string these pages use); the few
strings the dictionary lacks (dates, “Laoximen”, composed lines) are written as plain English.

Pop-ups follow A–F: A = `cheinAlert` (claim, gift, give up, location settings), B = `cheinActions` (change shop),
C = `l04Sheet` / `.cheinPresentation(.medium)` (公平规则, share, plate help), D = `CheinTallSheet` (stamp detail),
E = `fullScreenCover` (stamp-earn), F = L04 push. No new NavigationStack (`check_no_nested_navigation_stack.py`: ok).
White primary buttons (`CheinButton`). Haptics only (`.success` on stamp, kit haptics on taps); no sounds.

## Data and endpoints

- **Passport stats read the server** (QA-051): the 漫游护照 pane (`l01Passport()`) and page (`l04Summary()`) already read
  `GET /api/roam/passport/summary` (+ growth center for streak / Lv / EXP). Fixed here: the pushed page's 集邮册 tile still
  said “7 张本机邮票” (a sample number) in a live session — it now shows no count when live.
- **Seasonal stamps: no backend.** Searched `XXsocietyee/chengyin` (`chengyinhub-admin` api controllers) and the mini-program:
  only `/api/roam/stamp/{create,exchange,received,list}` (the 城市签 photo exchange; the mini-program's `stamp-album` reads
  `/api/roam/stamp/list`), `/api/roam/passport/{history,record,summary}` and `/api/badge/wall-v2`. Nothing for books,
  stations, plate codes, merchant colour versions, numbered rewards or pickup.
- So the pages read a new provider protocol **`L04SeasonData`** (`L04SeasonData.swift`, no `Core` types): nothing registers
  it yet. `L04SeasonSource.current` = live provider if registered → otherwise the prototype sample **only while
  `CheinFeature.v4Review1219`** (Debug; marked on screen “示例数据 · 季节印章接口还没上线，仅 Debug 评审版显示”) → otherwise
  the unavailable state (季节印章还没开放). Release never shows the sample (`CheinData.releaseSamplePages` untouched).
- **No server writes invented**: stamping, claiming, changing shop, gifting, giving up, 开启上新提醒, 下一季提醒 and 报告站牌问题
  only change local sample state or show the prototype's toast. The earn cover reads no location and uploads nothing.

### Missing endpoints (for the backend)

| Method | Path (proposal) | Fields | Page |
|---|---|---|---|
| GET | `/api/season/books?city=` | city; current book id; per book: id, name, kind (limited/always/ended), startAt, endAt, total, got (this member), hasHidden, pin key / iconUrl (started + line-art) | passport-sets |
| GET | `/api/season/books/{id}` | book fields + stamps[]: no, name, stationName, stationLat/Lng (for the map pin), gotAt, peopleCount, pin key; merchant: name, poiId, unlockedAt; hidden: name, hint, peopleCount, foundAt; reward: total, left, numberHeld; shops[]: id, name, address, hours, distance, left | stamp-set, stamp detail, set-reward |
| POST | `/api/season/stamp` | bookId, stationId, plateCode, one-time lat/lng (not stored as a track); → earned / far (distance) / already / badCode | stamp-earn |
| POST | `/api/season/merchant-unlock` (or a field on the existing merchant verification) | bookId, stationId, order / verification id | stamp-earn `merchant` |
| POST | `/api/season/reward/claim` | bookId, tier (pin / postcard), shopId, idempotencyKey; → number, pickupCode, holdUntil | set-reward |
| POST | `/api/season/reward/{number}/shop` · `/gift` · `/release` | shopId · friend member id · — | set-reward pass |
| GET | `/api/season/reward/{number}` | status (held / pickedUp / expired / soldOut), pickedUpAt | set-reward claimed / picked-up / expired |
| POST | `/api/season/subscribe` | city, kind (newBook / nextSeason) | passport-sets empty, set-reward sold-out |
| POST | `/api/season/plate-report` | stationId, note | stamp-earn 找不到站牌码 |

## Files

- New: `CheinRoute/CheinFeature.swift`; `L04Passport/{L04SeasonData,L04SeasonKit,L04SeasonShare,SeasonSetsPage,StampSetPage,StampEarnCover,SetRewardPage}.swift`;
  `CheinAssets/assets/badges/*.webp` (46).
- Changed: `L04Passport/Catalog.swift` (gated `seasonPages`), `L04Chrome.swift` (router cases), `PassportPage.swift`
  (季节印章 tile, live 集邮册 count), `pages.txt`; `L01Frame/Fixtures.swift` + `L01APictures.swift` (pane tile);
  `Tests/L04PassportTests/Contract.swift` (ids incl. gated ones, sample + pin-art tests);
  `.github/workflows/cheinui-compile.yml` (also runs on PRs into `native/v4-*`, so this lane's PR gets the compile check).

## Checks

- `python3 Tests/ContractChecks/check_no_nested_navigation_stack.py`: ok.
- Contract ratchet (`tools/ci/contract_ratchet.py`): 308 failing after this change = 308 on `native/v4-1219` before it (no new failures).
- Swift compile: this container has no Swift toolchain; the `cheinui-compile` workflow on the PR is the compile check.

## Open questions

1. Stamp glyphs / plate colours per stamp are the prototype's choice (place initial in a ring) — confirm or name glyphs.
2. `stamp-earn` in the app needs a real camera scan of the plate code and a one-time location read; the review build
   keeps the prototype's “模拟扫到站牌码” button. Which scanner (the existing `scan-entry` camera?) should it reuse?
3. The 集邮册 (`p3-stamp-album`) card entry to 季节印章 (prototype `passport.js` `start` hook) lives in another lane's page;
   not added here — only the roam passport tab entries were in this lane's scope.
4. 审图号 on the earn map is shown in zh only (prototype: region cn); the map is a static picture, not a live map.

## Mini-program issues found

None for this lane: the mini-program has no seasonal stamp books; its 集邮册 / 勋章墙 pages were only used as art and
behaviour references.
