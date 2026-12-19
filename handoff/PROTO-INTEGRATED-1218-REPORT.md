# Prototype integration 12-18 — report (`proto/integrated-1218`)

Owner ask (12-18): "Incorporate all the new features and pages into the existing HTML files and mark them clearly so I
can make the necessary updates." Brief: `handoff/cloud-1218/PROTO-INTEGRATE.md` (branch `cloud/1218-briefs`).
HTML prototype only; only `proto/` and `handoff/` changed.

**Start here:** `proto/index.html#/whats-new-1218` — the first row in the review list. It has every new page, its
feature, why, what it replaces or extends, its entry, a link per state, and the open owner questions.

## 12-19 · owner review feedback (what changed)

Brief: scheduled task `cloud-1219 proto-review-fixes`. Branch `proto/integrated-1218` (first fast-forwarded to
`origin/proto/integrated-1218-i18n`, `c2476a5ce`). Only `proto/` and `handoff/` changed; pushed after every commit.
Index of the changes: `proto/index.html#/whats-new-1218?state=owner-1219`.

### 1. Creators feature removed

Owner: *“we already have our own gameplay templates, stick to the previous page layout; we already have My Page”.*
- Deleted `mini-template`, `walk-record`, `template-fork`, `creator-page` (`pages/zz-bets-clubs/{mini-template,walk-record,creator}.js`),
  their registry entries (`00-review-status.js`, `01-review-1218.js`, feature `creators` in `P.reviewBets`), the whats-new rows
  and the open questions; `REFERENCES.md` rows and the lane header comments updated. `manifest.js` regenerated (133 modules).
- Entry rows removed: 发布 tab 迷你模板 / 边走边录, 我的 创作者主页, 主题详情 用这个模板.
- **发布 (`template`), 我的 (`me`), 主题详情 (`topic-detail`) are back to their pre-12-18 layout.** Checked by rendering each
  (zh + en; `template` normal / loading, `me` normal, `topic-detail` normal / loading) on this branch and on
  `origin/proto/popups-tall`: the screen text is identical. Two integration rows stay **outside** those default layouts:
  - 发布 **merchant view only** (`template?state=merchant…`) keeps the 招牌收藏品 row → `sc-merchant-home` (the collectible lane's only merchant entry);
  - 我的城市收藏 (`sc-collection`) moved from 我的 to a row on top of **收集册** (`collection-book`) — that is the other option of the open question “5th deck of 收藏册 vs row on 我的”.
- The clubs lane's `topic-detail` 新增 block (`via=session`, states `club-session` / `club-ended`) is the club-meetups feature, not creators, and stays.

### 2. 2026 城市年报 removed

`year-review` (page, CSS, registry, whats-new row, its 更多回顾 row on `tools-monthly-recap`) is gone. 本周城市日记 and 最近一局回顾 stay.

### 3. Seasonal stamps redesigned with the mini-program badge art

- **Art:** the stamps are now the owner's enamel pins from the mini-program badge wall — `chengyinhub-xcx/subpackageP3/pages/badge-wall/index/enamel-pin.js`
  + `glyphs.js` (copied unchanged to `proto/assets/badges/src/`, commit `c058481b`), the same renderer behind 开始在场 / 完成一程
  (`assets/xcx/badge-arrival.png`). `proto/assets/badges/build-badges.js` renders 46 WebP (360 px, ~1 MB total) with Playwright:
  12 stamps × {base = silver, not yet = the renderer's own line-art “locked” mode, merchant colour version = gold in the merchant's two
  colours}, hidden 夜雪·九曲桥 (幻彩 when found, “?” line art before), one cover pin per stamp book (started / not started), and the
  numbered reward pin (white card / gold card). Stamps have no glyph in `glyphs.js`, so each gets its place's first character in a ring
  (the badge wall's fallback is also a name-initial badge); characters use a 19-glyph subset of Noto Serif SC (OFL). Sources: `assets/badges/SOURCES.md`.
  Checked and not used: `pages/club/badges` (server `iconUrl`s, none public), `components/cy/badge` (a status pill),
  `album-intro/{stamp,medal}.png` (Fluent Emoji, not owner artwork), `member-medal-icon-contract` (medal icons come from `medalImg`
  on the server, fallback `subpackageMember/images/album/medal-3d.png` = Fluent Emoji). No OSS/CDN URL was needed.
- **`passport-sets`** (Garmin badges / WHOOP / Mindvalley / Tripadvisor patterns, no branding copied): dark radial background; season
  header = the set's pin large with a glow, 本季限定 · 上海, 冬季·老城, a 还剩 72 天 chip, thin progress 9 / 12, “再盖 3 枚…”; 最近盖到
  row of large pins (scrolls sideways); filter chips 全部 / 限时 / 常驻 / 已结束; each book as one big pin with its progress on the
  pin (9/12, 已集齐 in gold) — no cards, no borders. Ended books dim, a book not started is a line-art silhouette, signed-out shows
  every book as a silhouette and a 登录 button.
- **`stamp-set`**: big count 9 / 12 + time left + thin bar; the reward row shows the numbered pin; chips 全部 / 已盖 / 未盖
  (Garmin Earned / Available); the 12 pins on a staggered honeycomb (middle column offset), earned pins lit with a shadow, not-yet
  pins dim line art, a gold corner dot = merchant colour version available; 隐藏款 “?” silhouette with the clue. Tap → **stamp detail
  is a type-D tall sheet** (large title, round ×, share as the round secondary button, pinned dock): big pin (base + merchant side by
  side when there is a merchant version), earned date + how, merchant version row, **同一册的其他印章** row (Garmin related badges).
- **`stamp-earn`** / **`set-reward`**: same pins (press-in animation, base → merchant flip, numbered pin with #378 / 500).
  The p3-stamp-album card and the roam 季节印章 tile use the set pin too.
- All states kept: limited / always / ended, hidden (unknown / found), merchant colour version (locked / unlocked), numbered reward,
  sold-out, expired, signed-out, loading, empty, error. English added to `i18n.js` (55 strings).

### 4. Pop-ups: every one on the A–F kit

Full list (id · page · before → after) and per-sheet checks: **`handoff/POPUP-INVENTORY.md`**.
- **活动导演台 (`club-director`)**: all 11 sheets lose their own header / thin ✕ / geometry (`.sheet:has(.cdirect-sheet)` …) and use the
  kit: 成员 / 更多 / 退出与暂停规则 / 定向广播 / 角色分配 are D (large title, round ×, page behind scales back), 商家 / 出示团码 /
  章节控制 / 队伍进度 / 现场事件 are C; the primary pill (+ grey note) sits in the pinned dock; 定向广播 from 成员 is the kit's second
  card; **结束主题 / 结束活动 / 取消本场 are type-A alerts** (`P.openDialog`, red OK).
- **Kit (`proto.js`)**: page-drawn sheet headers are adopted (D: large title + round × + ‹ secondary + ✓/完成 → docked pill; C: the
  round × / centred title / ✓ header); a sheet returning `{ alert }` opens as A; alerts take an optional 3rd button; sheets never
  scroll sideways.
- **Other conversions**: clubs `B.dangerSheet` (退出 / 解散 / 移出 / 拒绝队伍, 结束活动 / 结束主题, 取消报名, 解除收款) C → A; publish
  flow sheets (template-editor, publish-topic, project-edit, publish-activity, game-import) own headers → kit; merchant-intro /
  search filters → kit D header; participation detail C → D; badge-wall badge → kit D; photo viewers (square, template, topic,
  journey, poi, channel image viewer) → E covers; publish preview D → E; character card (custom overlay) → D; discord lane glass +
  grabber → kit; 搜索报名人 title no longer scrolls above the sheet.
- Pages whose container changed are marked `{kind:'redesign', status:'pending', date:'12-19'}` (review panel 改版 · 待审).

### 5. Checks (12-19)

- `node vm.Script` on every edited JS: `proto.js`, `i18n.js`, `manifest.js`, `pages/core/00-review-status.js`, `01-review-1218.js`,
  `pages/bets-passport/{_shared,passport,recaps}.js`, `pages/zz-bets-clubs/00-shared.js`, `pages/zzz-integrate-1218/{entries,whats-new}.js`,
  `pages/clubs-b/{club-director,00-shared}.js`, `pages/clubs-a/{00-shared,ops}.js`, `pages/channel/{_shared,discord2}.js`,
  `pages/topic-template/{native,game-import,publish-template,publish-topic,template,topic,zz-opt}.js`,
  `pages/roam-journey/{p3,journey,roam}.js`, `pages/home-search/social.js`, `pages/ticketing-a/participation.js`,
  `assets/badges/build-badges.js` — all pass.
- **Pages** (headless Chromium, 402×874, `index.html?phone`, zh + en): every remaining 12-18 page in every state plus `whats-new-1218`,
  `club-director`, `template`, `me`, `topic-detail`, `collection-book`, `p3-stamp-album`, `p3-badge-wall`, `roam`, `team-detail`,
  `participation-list`, `tools-monthly-recap`, `play-recap` — **644 page-states: 0 page errors, 0 wrong-page loads, 0 horizontal
  scroll, last element reachable after scrolling** (only console output: Chromium's “Blocked call to navigator.vibrate” on 6
  states, a haptic without a user gesture in headless — harmless).
- **Pop-ups**: 361 sheets opened in zh and en (see the inventory): **0 clipped at the bottom (last element visible after scrolling),
  0 sideways scroll, every D has the kit header and scales the parent back, every C / D has the round ×, 0 errors.**
  Flows clicked: 成员 → 定向广播 (second card), 更多 → 结束主题 → A alert → OK (toast 主题已结束), 解散队伍 A alert with 3 buttons,
  channel image viewer as E.

### Not verified / open

- Real-device feel (spring, swipe-dismiss on the adopted headers) was only checked headless; screenshots were looked at, not compared
  pixel by pixel.
- `roam-session` sheets were not opened (the page freezes headless Chromium, also on 12-18).
- Pre-existing English gaps on pages this task did not touch remain (e.g. parts of `roam`, `me` error copy, `participation-list`
  route text, three `crew-diary` “Stamped 仓” lines — the single seal glyph is intentional).
- The badge art was rendered from the owner's renderer, but the stamp glyph (place initial in a ring) and the plate colours / shapes
  per stamp are this task's choice — please confirm or name the glyphs you want.
- `games/world/index.html` asks for a cdnjs script that this sandbox blocks (it is not one of the pages above).
- `proto/dist/` was not rebuilt (it was not rebuilt on 12-18 either; `python3 build_bundle.py` when needed).

## 12-18 integration (original report)

## 1. Merges

Branch `proto/integrated-1218` was cut from `origin/proto/popups-tall` (`24de39fd3`, pop-up rules A–F). Merged in order,
pushed after each merge:

| # | Branch | Head merged | Conflicts and how they were resolved |
|---|---|---|---|
| 1 | `proto/ar-3d-import` | `66e7156c9` | none (fast-forward content, merged `--no-ff`) |
| 2 | `proto/bets-passport-recaps` | `4e3b595c7` | `00-review-status.js`: kept both sides' entries. `i18n.js`: 3-way key merge (no clashing keys). `manifest.js`: regenerated. |
| 3 | `proto/bets-scan-collectible` | `de2ff5f1d` | `i18n.js`: 3-way key merge. **3 keys were translated differently** by passport and scan-collectible: 常驻 / 限时 / 隐藏款. The merge took scan-collectible's shorter wording (**Always here / Limited / Hidden**) over passport's (Always on / Limited time / Hidden stamp), because the dictionary is global and these words are rarity tags in one lane and section headers in the other. Change them in `proto/i18n.js` if you prefer passport's. `manifest.js`: regenerated. |
| 4 | `proto/bets-clubs-creators` | `b7c3bc6ab` | `i18n.js` 3-way merge; `manifest.js` regenerated |
| 4b | `proto/bets-clubs-creators` (late fix, re-fetched at the end) | `debbb5ffd` | `i18n.js` 3-way merge. The fix changes behaviour: **members keep the mini-program's 主题详情** (`topic-detail`, `via=session`), with a yellow dashed 新增 block (states `club-session` / `club-ended`). `club-event` is now only the one-screen invite page opened from a shared link. `team-create` is capped at 4. The integration follow-ups are in the same merge commit: the club-detail entries point to the member topic detail, and the registry keeps the lane's structured `why` object as `whyDetail` so its `#pp-why` box still renders (`zz-bets-clubs/00-shared.js` now reads `whyDetail`). |

**Other prototype branches from 12-17 / 12-18 (`git branch -r | grep proto/`):**

| Branch | Date | Merged? | Why |
|---|---|---|---|
| `proto/director-xcx` | 12-18 | no | Its code fix (club-director dialog observer loop) is **already in** `popups-tall`. The only remaining delta is 8 lines in `handoff/LANE-DIRECTOR-REPORT.md` (the click-through note), and the report doesn't say "pending owner review". |
| `proto/xcx-shots` | 12-17 | no | A screenshot-capture lane (mini-program reference shots in `proto/refs/xcx/`, no page code). It's 181 commits behind `popups-tall` and has no `LANE-XCX-SHOTS-REPORT.md` yet, so it isn't "pending owner review". Merge it on its own when the capture lane finishes. |
| `proto/player-html` | 12-12 | n/a | Old (v36); already fully contained in `popups-tall`. |

## 2. Marking

- **Registry:** `proto/pages/core/01-review-1218.js` adds fields to the 25 new pages, all still
  `{kind:'new', status:'pending', date:'12-18'}`:
  - `bet`: one of `passport`, `recaps`, `collectible`, `clubs`, `ar`, `popups` (`creators` removed 12-19);
  - `why`: one line;
  - `ext`: the page it replaces or extends;
  - `entry`: where its entry point is.

  It's a separate file so lane re-merges never conflict with it. Feature names are in `P.reviewBets`.
- **Left list (review panel, `proto.js`):**
  - `whats-new-1218` is pinned first.
  - There are two filter chips: **全部页面** and **新增 · 待审 (N)**. N = every `kind:'new'` page still pending; today that's 25 plus `club-director` from 12-17.
  - New pages are grouped under their feature. 12-17's `club-director` sits under "其他新页面（更早）".
  - Redesigns pending review are listed under their own head, 改版 · 待审.
  - The 当前页面 note now shows the feature, why, what it replaces or extends, and the entry.
- **Banner:**
  - Every new page shows a small orange top tag: **新 · <feature> · 待审** (English: "NEW · <feature> · pending review").
  - It appears in review mode only: shown at `index.html`, hidden at `index.html?phone` (clean screenshots), and shown again at `?phone&review=1`.
- **Entry points** are dashed in orange in review mode. Any element on an existing page that pushes to a new pending page gets the outline (generated CSS in `zzz-integrate-1218/entries.js`). That covers the entries added here and the ones the lanes added.

## 3. Entry points

Added in `proto/pages/zzz-integrate-1218/entries.js`. These are render wrappers; delete that file to drop them all.

| Existing page | New entry → page |
|---|---|
| `roam` · 漫游护照 tab | first tile **季节印章** → `passport-sets` |
| `collection-book` (收集册) | row **我的城市收藏** on top → `sc-collection` (12-19: moved off 我的; open question: 5th deck of 收藏册 vs row) |
| `club-detail` | rows above the tabs: **下一场聚会** → `topic-detail` (`via=session`, `club-session` member view with the lane's 新增 block → `meetup-checkin`, `pickup-teams`, `club-calendar`); **俱乐部日历** → `club-calendar`; **分享出去的邀请页** → `club-event` |
| `template` (发布 tab) | merchant view only (`?state=merchant`): **招牌收藏品** → `sc-merchant-home` → `sc-make`; the default 发布 tab is unchanged |
| `template-editor` | section **扫码 · 显形** under 参与方式 → `station-reveal` (note: on open this page auto-shows the 选择玩法 sheet, so close it to see the row) |
| `scan-entry` (扫一扫) | 4th button **显形 AR** → `ar-reveal` |

**Already wired by the lanes (now also dashed):**
- 集邮册 (`p3-stamp-album`) card → `passport-sets`;
- 月度回顾 (`tools-monthly-recap`) rows → `crew-diary`, `game-recap`;
- `play-recap` button → `game-recap`;
- `poi-detail` 常客 row → `station-legend`.

**In-page chains:**
- `passport-sets` → `stamp-set` → `stamp-earn` / `set-reward`;
- `sc-collection` → `sc-item` → `sc-find` → `sc-clip`.

## 4. Checks

- `node -e` `vm.Script` on every edited JS: `proto.js`, `manifest.js`, `i18n.js`, `pages/core/00-review-status.js`,
  `pages/core/01-review-1218.js`, `pages/zz-bets-clubs/00-shared.js`, `pages/zzz-integrate-1218/*.js`. All pass.
- **Headless Chromium (Playwright), 402×874, `index.html?phone`:**
  - Opened every new page in every state, zh and `lang=en`: 25 pages + `whats-new-1218` = **402 page-states**.
  - Results: 0 render errors, 0 page errors, 0 wrong-page loads, 0 horizontal scroll. The banner is hidden in clean `?phone`.
  - With `&review=1` the banner shows (zh 「新 · 护照 2.0 · 季节印章 · 待审」, en "NEW · Passport 2.0 · seasonal stamps · pending review").
  - The only console output is Chromium's "Blocked call to navigator.vibrate" on 6 states (sc-find collected / hidden, sc-make submitted, ar-reveal plane-placed / marker-tracked, stamp-earn earned). That's a haptic called without a user gesture in headless; it's harmless.
- **Entry points:** each of the 12 entries above was clicked in `?phone&review=1`. Each shows the dashed outline and pushes the right page.
- **CJK left in English mode:**
  - Mostly intentional single seal glyphs (园 / 香 / 城 / 收 …, as the lane reports say), plus quoted Chinese UI terms in the whats-new questions.
  - Real gaps (they come from `proto/ar-3d-import`, not from the merge): `station-reveal` states `uploading` (上传中), `converting` (正在把 USDZ 转成 GLB) and `approved` (扫中这一站后就能看到它) have untranslated dynamic strings.

## 5. Review URLs

Serve with `cd proto && python3 -m http.server 8842`. Review mode (panel, banner, dashed entries): `index.html#/<id>?state=<s>`. Clean phone shot: `index.html?phone#/<id>?state=<s>`; add `&review=1` to keep the marks. English: add `?lang=en`.

- Index: `http://127.0.0.1:8842/index.html#/whats-new-1218` (states: `normal`, `owner-1219`, `passport`, `recaps`, `collectible`, `clubs`, `ar`, `popups`, `questions`)

### 护照 2.0 · 季节印章 · Passport 2.0 · seasonal stamps (4)

| Page | Why | Replaces / extends | Entry | Review links |
|---|---|---|---|---|
| `passport-sets` 季节印章 | 季节印章册列表（限时 / 常驻 / 已结束）；扩展集邮册和漫游护照，App 新增页 | p3-stamp-album · roam 漫游护照 | roam 漫游护照 → 季节印章；集邮册顶部卡片 | [`normal`](http://127.0.0.1:8842/index.html#/passport-sets?state=normal) · [`loading`](http://127.0.0.1:8842/index.html#/passport-sets?state=loading) · [`empty`](http://127.0.0.1:8842/index.html#/passport-sets?state=empty) · [`error`](http://127.0.0.1:8842/index.html#/passport-sets?state=error) · [`signed-out`](http://127.0.0.1:8842/index.html#/passport-sets?state=signed-out) |
| `stamp-set` 冬季·老城 | 一册 12 枚印章的进度、隐藏款、商家彩色版；扩展集邮册，App 新增页 | p3-stamp-album | passport-sets | [`normal`](http://127.0.0.1:8842/index.html#/stamp-set?state=normal) · [`complete`](http://127.0.0.1:8842/index.html#/stamp-set?state=complete) · [`complete-hidden`](http://127.0.0.1:8842/index.html#/stamp-set?state=complete-hidden) · [`ended`](http://127.0.0.1:8842/index.html#/stamp-set?state=ended) · [`signed-out`](http://127.0.0.1:8842/index.html#/stamp-set?state=signed-out) · [`loading`](http://127.0.0.1:8842/index.html#/stamp-set?state=loading) · [`sheet-base`](http://127.0.0.1:8842/index.html#/stamp-set?state=sheet-base) · [`sheet-merchant`](http://127.0.0.1:8842/index.html#/stamp-set?state=sheet-merchant) · [`sheet-empty`](http://127.0.0.1:8842/index.html#/stamp-set?state=sheet-empty) · [`sheet-hidden`](http://127.0.0.1:8842/index.html#/stamp-set?state=sheet-hidden) · [`sheet-hidden-found`](http://127.0.0.1:8842/index.html#/stamp-set?state=sheet-hidden-found) |
| `stamp-earn` 盖章 | 定位 + 扫站牌码盖章（免费），到店解锁彩色版；扩展城市印章盖章流程 | city-stamp（/subpackageRoam/citystamp） | stamp-set | [`locating`](http://127.0.0.1:8842/index.html#/stamp-earn?state=locating) · [`normal`](http://127.0.0.1:8842/index.html#/stamp-earn?state=normal) · [`scan`](http://127.0.0.1:8842/index.html#/stamp-earn?state=scan) · [`earned`](http://127.0.0.1:8842/index.html#/stamp-earn?state=earned) · [`merchant`](http://127.0.0.1:8842/index.html#/stamp-earn?state=merchant) · [`far`](http://127.0.0.1:8842/index.html#/stamp-earn?state=far) · [`already`](http://127.0.0.1:8842/index.html#/stamp-earn?state=already) · [`bad-code`](http://127.0.0.1:8842/index.html#/stamp-earn?state=bad-code) · [`loc-denied`](http://127.0.0.1:8842/index.html#/stamp-earn?state=loc-denied) |
| `set-reward` 集齐奖励 | 集齐奖励：编号徽章 / 明信片、取件码；仅 App | 仅 App | stamp-set | [`normal`](http://127.0.0.1:8842/index.html#/set-reward?state=normal) · [`claim-gold`](http://127.0.0.1:8842/index.html#/set-reward?state=claim-gold) · [`locked`](http://127.0.0.1:8842/index.html#/set-reward?state=locked) · [`claimed`](http://127.0.0.1:8842/index.html#/set-reward?state=claimed) · [`picked-up`](http://127.0.0.1:8842/index.html#/set-reward?state=picked-up) · [`sold-out`](http://127.0.0.1:8842/index.html#/set-reward?state=sold-out) · [`expired`](http://127.0.0.1:8842/index.html#/set-reward?state=expired) |

### 回顾 · 故事 · Recaps · stories (3)

| Page | Why | Replaces / extends | Entry | Review links |
|---|---|---|---|---|
| `game-recap` 本局回顾 | 本局故事式回顾，可导出 9:16 / 3:4；扩展本局结算页，App 新增 | play-recap | play-recap「看故事回顾」；月度回顾 | [`normal`](http://127.0.0.1:8842/index.html#/game-recap?state=normal) · [`stations`](http://127.0.0.1:8842/index.html#/game-recap?state=stations) · [`stamps`](http://127.0.0.1:8842/index.html#/game-recap?state=stamps) · [`photos`](http://127.0.0.1:8842/index.html#/game-recap?state=photos) · [`numbers`](http://127.0.0.1:8842/index.html#/game-recap?state=numbers) · [`persona`](http://127.0.0.1:8842/index.html#/game-recap?state=persona) |
| `crew-diary` 本周城市日记 | 俱乐部 / 好友小队的本周城市日记（足迹单独同意）；仅 App | 仅 App | tools-monthly-recap「更多回顾」 | [`normal`](http://127.0.0.1:8842/index.html#/crew-diary?state=normal) · [`friends`](http://127.0.0.1:8842/index.html#/crew-diary?state=friends) · [`empty`](http://127.0.0.1:8842/index.html#/crew-diary?state=empty) · [`not-sharing`](http://127.0.0.1:8842/index.html#/crew-diary?state=not-sharing) · [`loading`](http://127.0.0.1:8842/index.html#/crew-diary?state=loading) · [`signed-out`](http://127.0.0.1:8842/index.html#/crew-diary?state=signed-out) |

### 扫码收藏品 · Scan-to-collectible (6)

| Page | Why | Replaces / extends | Entry | Review links |
|---|---|---|---|---|
| `sc-merchant-home` 商家 | 商家首页新增「招牌收藏品」一行（邀请 / 审核 / 上线 / 暂停）；扩展小程序商家首页 | /pages/merchant/index（原型无此页） | 发布 · 商家身份（template?state=merchant） | [`none`](http://127.0.0.1:8842/index.html#/sc-merchant-home?state=none) · [`review`](http://127.0.0.1:8842/index.html#/sc-merchant-home?state=review) · [`rejected`](http://127.0.0.1:8842/index.html#/sc-merchant-home?state=rejected) · [`live`](http://127.0.0.1:8842/index.html#/sc-merchant-home?state=live) · [`paused`](http://127.0.0.1:8842/index.html#/sc-merchant-home?state=paused) |
| `sc-find` 找到收藏品 | 到店在 AR 里找到并收下收藏品；仅 App | 仅 App | sc-collection / sc-item | [`coaching`](http://127.0.0.1:8842/index.html#/sc-find?state=coaching) · [`low-light`](http://127.0.0.1:8842/index.html#/sc-find?state=low-light) · [`placed`](http://127.0.0.1:8842/index.html#/sc-find?state=placed) · [`object`](http://127.0.0.1:8842/index.html#/sc-find?state=object) · [`consent`](http://127.0.0.1:8842/index.html#/sc-find?state=consent) · [`collected`](http://127.0.0.1:8842/index.html#/sc-find?state=collected) · [`hidden`](http://127.0.0.1:8842/index.html#/sc-find?state=hidden) · [`already`](http://127.0.0.1:8842/index.html#/sc-find?state=already) · [`not-here`](http://127.0.0.1:8842/index.html#/sc-find?state=not-here) · [`ended`](http://127.0.0.1:8842/index.html#/sc-find?state=ended) |
| `sc-collection` 我的城市收藏 | 我的城市收藏：贴纸格子、未找到剪影、按区筛选；仅 App（放 收藏册 还是 我的 待定） | 仅 App（相邻 collection-book） | 我的 → 收集册下方 | [`normal`](http://127.0.0.1:8842/index.html#/sc-collection?state=normal) · [`district`](http://127.0.0.1:8842/index.html#/sc-collection?state=district) · [`empty`](http://127.0.0.1:8842/index.html#/sc-collection?state=empty) · [`loading`](http://127.0.0.1:8842/index.html#/sc-collection?state=loading) · [`error`](http://127.0.0.1:8842/index.html#/sc-collection?state=error) · [`signed-out`](http://127.0.0.1:8842/index.html#/sc-collection?state=signed-out) |
| `sc-item` 收藏品 | 收藏品详情：店铺、地址、第几位收藏者、可删除找到记录；仅 App | 仅 App | sc-collection | [`normal`](http://127.0.0.1:8842/index.html#/sc-item?state=normal) · [`hidden`](http://127.0.0.1:8842/index.html#/sc-item?state=hidden) · [`limited`](http://127.0.0.1:8842/index.html#/sc-item?state=limited) · [`locked`](http://127.0.0.1:8842/index.html#/sc-item?state=locked) · [`locked-hidden`](http://127.0.0.1:8842/index.html#/sc-item?state=locked-hidden) |
| `sc-clip` 回顾片 | 收下后的 9:16 回顾片和 3:4 卡片，系统分享；仅 App | 仅 App | sc-find 收下后 | [`making`](http://127.0.0.1:8842/index.html#/sc-clip?state=making) · [`video`](http://127.0.0.1:8842/index.html#/sc-clip?state=video) · [`card`](http://127.0.0.1:8842/index.html#/sc-clip?state=card) |
| `sc-make` 招牌收藏品 | 商家把招牌做成收藏品：扫描或导入模型 → 详情 → 预览 → 提审；仅 App | 仅 App | sc-merchant-home | [`intro`](http://127.0.0.1:8842/index.html#/sc-make?state=intro) · [`no-lidar`](http://127.0.0.1:8842/index.html#/sc-make?state=no-lidar) · [`ready`](http://127.0.0.1:8842/index.html#/sc-make?state=ready) · [`capturing`](http://127.0.0.1:8842/index.html#/sc-make?state=capturing) · [`low-light`](http://127.0.0.1:8842/index.html#/sc-make?state=low-light) · [`flip`](http://127.0.0.1:8842/index.html#/sc-make?state=flip) · [`processing`](http://127.0.0.1:8842/index.html#/sc-make?state=processing) · [`process-error`](http://127.0.0.1:8842/index.html#/sc-make?state=process-error) · [`import`](http://127.0.0.1:8842/index.html#/sc-make?state=import) · [`heavy`](http://127.0.0.1:8842/index.html#/sc-make?state=heavy) · [`blocked`](http://127.0.0.1:8842/index.html#/sc-make?state=blocked) · [`details`](http://127.0.0.1:8842/index.html#/sc-make?state=details) · [`rejected`](http://127.0.0.1:8842/index.html#/sc-make?state=rejected) · [`preview`](http://127.0.0.1:8842/index.html#/sc-make?state=preview) · [`submitted`](http://127.0.0.1:8842/index.html#/sc-make?state=submitted) |

### 俱乐部 · 聚会 · Club meetups (5)

| Page | Why | Replaces / extends | Entry | Review links |
|---|---|---|---|---|
| `club-event` 活动邀请页 | 分享链接打开的一屏活动邀请页（对方可能不是成员）：我去 / 打开俱乐部；仅 App，成员看活动仍用主题详情 | 不替换（成员用 topic-detail 新增块） | club-detail → 分享出去的邀请页 | [`normal`](http://127.0.0.1:8842/index.html#/club-event?state=normal) · [`going`](http://127.0.0.1:8842/index.html#/club-event?state=going) · [`paid`](http://127.0.0.1:8842/index.html#/club-event?state=paid) · [`full`](http://127.0.0.1:8842/index.html#/club-event?state=full) · [`ended`](http://127.0.0.1:8842/index.html#/club-event?state=ended) · [`cancelled`](http://127.0.0.1:8842/index.html#/club-event?state=cancelled) · [`error`](http://127.0.0.1:8842/index.html#/club-event?state=error) |
| `club-calendar` 俱乐部日历 | 订阅俱乐部日历（webcal），即将开始 / 往期，点一场进主题详情成员视图；仅 App | 仅 App | club-detail → 俱乐部日历；topic-detail 新增块 | [`normal`](http://127.0.0.1:8842/index.html#/club-calendar?state=normal) · [`subscribed`](http://127.0.0.1:8842/index.html#/club-calendar?state=subscribed) · [`empty`](http://127.0.0.1:8842/index.html#/club-calendar?state=empty) · [`loading`](http://127.0.0.1:8842/index.html#/club-calendar?state=loading) |
| `meetup-checkin` 到场签到 | 集合点 200 米内签到 →「亲临现场」章和奖牌；扩展小程序俱乐部签到 | 小程序 club/checkin-detail | topic-detail 新增块（club-session） | [`normal`](http://127.0.0.1:8842/index.html#/meetup-checkin?state=normal) · [`near`](http://127.0.0.1:8842/index.html#/meetup-checkin?state=near) · [`checked`](http://127.0.0.1:8842/index.html#/meetup-checkin?state=checked) · [`early`](http://127.0.0.1:8842/index.html#/meetup-checkin?state=early) · [`no-location`](http://127.0.0.1:8842/index.html#/meetup-checkin?state=no-location) · [`no-app`](http://127.0.0.1:8842/index.html#/meetup-checkin?state=no-app) · [`leader`](http://127.0.0.1:8842/index.html#/meetup-checkin?state=leader) |
| `station-legend` 常客 | 常客（近 90 天到访最多）榜单和可选商家福利；扩展站点详情（新增一行） | poi-detail | poi-detail 常客一行 | [`normal`](http://127.0.0.1:8842/index.html#/station-legend?state=normal) · [`legend`](http://127.0.0.1:8842/index.html#/station-legend?state=legend) · [`merchant`](http://127.0.0.1:8842/index.html#/station-legend?state=merchant) · [`place`](http://127.0.0.1:8842/index.html#/station-legend?state=place) · [`new`](http://127.0.0.1:8842/index.html#/station-legend?state=new) · [`none`](http://127.0.0.1:8842/index.html#/station-legend?state=none) · [`opted-out`](http://127.0.0.1:8842/index.html#/station-legend?state=opted-out) |
| `pickup-teams` 找队友 | 本场公开队伍 2–4 人（后端上限 4），实名后加入陌生人队伍；组队本身仍用原页面 | team-detail / team-join（不替换） | topic-detail 新增块（club-session） | [`normal`](http://127.0.0.1:8842/index.html#/pickup-teams?state=normal) · [`unverified`](http://127.0.0.1:8842/index.html#/pickup-teams?state=unverified) · [`joined`](http://127.0.0.1:8842/index.html#/pickup-teams?state=joined) · [`leader`](http://127.0.0.1:8842/index.html#/pickup-teams?state=leader) · [`all-full`](http://127.0.0.1:8842/index.html#/pickup-teams?state=all-full) · [`ended`](http://127.0.0.1:8842/index.html#/pickup-teams?state=ended) · [`no-ticket`](http://127.0.0.1:8842/index.html#/pickup-teams?state=no-ticket) |

### 显形 AR + 3D 导入 · AR reveal + 3D import (2)

| Page | Why | Replaces / extends | Entry | Review links |
|---|---|---|---|---|
| `station-reveal` 显形 | 显形站 AR 设置 + 导入 3D 模型（GLB / USDZ）；扩展小程序 publish/temp 扫码 · 显形 | template-editor（/pages/publish/temp） | template-editor → 参与方式下方 | [`normal`](http://127.0.0.1:8842/index.html#/station-reveal?state=normal) · [`off`](http://127.0.0.1:8842/index.html#/station-reveal?state=off) · [`marker`](http://127.0.0.1:8842/index.html#/station-reveal?state=marker) · [`privacy`](http://127.0.0.1:8842/index.html#/station-reveal?state=privacy) · [`uploading`](http://127.0.0.1:8842/index.html#/station-reveal?state=uploading) · [`converting`](http://127.0.0.1:8842/index.html#/station-reveal?state=converting) · [`review`](http://127.0.0.1:8842/index.html#/station-reveal?state=review) · [`usdz`](http://127.0.0.1:8842/index.html#/station-reveal?state=usdz) · [`heavy`](http://127.0.0.1:8842/index.html#/station-reveal?state=heavy) · [`too-big`](http://127.0.0.1:8842/index.html#/station-reveal?state=too-big) · [`approved`](http://127.0.0.1:8842/index.html#/station-reveal?state=approved) · [`rejected`](http://127.0.0.1:8842/index.html#/station-reveal?state=rejected) · [`shared`](http://127.0.0.1:8842/index.html#/station-reveal?state=shared) |
| `ar-reveal` 显形 · AR | 玩家显形 AR：放在地上 / 认一张图，看不到时改叠图；替换 playkit 扫码叠图 | /pages/playkit cy-scan-ar（ar-gate） | 扫一扫 → 显形 AR | [`normal`](http://127.0.0.1:8842/index.html#/ar-reveal?state=normal) · [`plane-find`](http://127.0.0.1:8842/index.html#/ar-reveal?state=plane-find) · [`plane-found`](http://127.0.0.1:8842/index.html#/ar-reveal?state=plane-found) · [`plane-placed`](http://127.0.0.1:8842/index.html#/ar-reveal?state=plane-placed) · [`marker-find`](http://127.0.0.1:8842/index.html#/ar-reveal?state=marker-find) · [`marker-tracked`](http://127.0.0.1:8842/index.html#/ar-reveal?state=marker-tracked) · [`fallback`](http://127.0.0.1:8842/index.html#/ar-reveal?state=fallback) |

### 弹层规范 · Pop-up rules (1)

| Page | Why | Replaces / extends | Entry | Review links |
|---|---|---|---|---|
| `popup-rules` 弹层规范 | 六种弹层类型（HIG）和高弹层状态变体的规范页；仅原型参考 | 仅原型（规范页） | 审核列表 | [`normal`](http://127.0.0.1:8842/index.html#/popup-rules?state=normal) · [`v-platform`](http://127.0.0.1:8842/index.html#/popup-rules?state=v-platform) · [`v-merchant`](http://127.0.0.1:8842/index.html#/popup-rules?state=v-merchant) · [`v-club`](http://127.0.0.1:8842/index.html#/popup-rules?state=v-club) · [`v-club-member`](http://127.0.0.1:8842/index.html#/popup-rules?state=v-club-member) · [`v-club-hidden`](http://127.0.0.1:8842/index.html#/popup-rules?state=v-club-hidden) · [`v-member`](http://127.0.0.1:8842/index.html#/popup-rules?state=v-member) · [`v-free`](http://127.0.0.1:8842/index.html#/popup-rules?state=v-free) · [`v-free-live`](http://127.0.0.1:8842/index.html#/popup-rules?state=v-free-live) · [`v-live`](http://127.0.0.1:8842/index.html#/popup-rules?state=v-live) · [`v-captain`](http://127.0.0.1:8842/index.html#/popup-rules?state=v-captain) · [`v-soldout`](http://127.0.0.1:8842/index.html#/popup-rules?state=v-soldout) · [`v-waitlist`](http://127.0.0.1:8842/index.html#/popup-rules?state=v-waitlist) · [`v-applied`](http://127.0.0.1:8842/index.html#/popup-rules?state=v-applied) · [`v-ended`](http://127.0.0.1:8842/index.html#/popup-rules?state=v-ended) · [`v-cancelled`](http://127.0.0.1:8842/index.html#/popup-rules?state=v-cancelled) · [`v-closed`](http://127.0.0.1:8842/index.html#/popup-rules?state=v-closed) · [`v-owner`](http://127.0.0.1:8842/index.html#/popup-rules?state=v-owner) · [`v-merchant-viewer`](http://127.0.0.1:8842/index.html#/popup-rules?state=v-merchant-viewer) |


The open owner questions per feature are on `#/whats-new-1218?state=questions` (41 in total), copied from:
- `handoff/BET-PASSPORT-RECAPS-REPORT.md` (passport + recaps);
- `handoff/BET-SCAN-COLLECTIBLE-REPORT.md`;
- `handoff/BET-CLUBS-CREATORS-REPORT.md` (after the late fix);
- `handoff/PROTO-AR-3D-IMPORT-REPORT.md`;
- `handoff/LANE-POPUPS-TALL-REPORT.md`.

## Files changed by the integration (besides the merges)

- `proto/proto.js`:
  - review panel: chip filter, feature groups, pinned index, why note, review banner;
  - `body.rv-mode`;
  - `#/<id>?state=<s>` hash links now honour the state.
- `proto/proto.css`: review-mark styles.
- `proto/pages/core/01-review-1218.js`: bet / why / ext / entry for the new pages.
- `proto/pages/zzz-integrate-1218/whats-new.js`: index page.
- `proto/pages/zzz-integrate-1218/entries.js`: entry points and the dashed outline.
- `proto/pages/zz-bets-clubs/00-shared.js`: its `#pp-why` box reads `whyDetail`.
- `proto/manifest.js`: regenerated (136 page modules).
