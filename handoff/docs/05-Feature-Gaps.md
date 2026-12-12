# 城印 Chein — App prototype vs mini-program: feature gaps

Date: 2026-12-11. This is a read-only audit; no project files were changed.

**Sources**
- **MP** = `/Volumes/iOS_Dev_Drive/Archives/mac-cleanup-20261210/mp/chengyinhub-xcx/`. All MP paths below are relative to it.
- **PROTO** = `/Volumes/iOS_Dev_Drive/chein-build/app/proto/pages/`.
- **Inventory** = `/Volumes/iOS_Dev_Drive/chein-build/overview/scan.json` (183 page records, 156 `P.page` registrations).

**Method**
- Every `app.json` page was matched to a prototype page by its `route` field.
- For player-facing pages, the MP `.wxml`/`.js` and the components in `usingComponents` were read for real features: `wx.*` calls, API paths, handlers and popups.
- Those features were then compared with the prototype page's states, sheets and render/bind code.

> **Caveat that applies to everything below.** The prototype is HTML. It never uses real sensors: there are no geolocation, camera, motion or microphone calls in `PROTO/**`. GPS arrival, QR scan, photo proof, step counting, compass and walking are all timers, taps or toasts. "Simulated" below means the screen exists but the native app must build the mechanism. That mechanism is where most of the real work is.

---

## 0. Coverage at a glance

| | Count |
|---|---|
| Pages in MP `app.json` (main + subpackages) | 171 |
| Pages with a matching prototype route (including `pass-reveal`) | 130 |
| Pages without a prototype page | 41. All are excluded below as merchant, co-op, organiser, placeholder or redirect pages; **none is a player-facing feature page** |
| Prototype pages with no MP route (app-only) | 30+ (channels, `dc-*`, monopoly, city-fog, orienteering, theme picker/editor, roam-start/session/map/passport, notifications, city-picker, topic-list, checkout-success, ticket-detail, team-create, follow-list, post-compose, login…) |

Also present in the prototype, mapped to MP pages not listed in `app.json`:
- `pass-reveal` → `subpackagePass/reveal/index`. It is in `app.json`, but the inventory route was missing. It lives at `PROTO/ticketing-a/market.js:266`.
- `template-shelf` → `pages/templatedetail/shelf/` exists on disk but is not registered in `app.json`.
- `withdraw-apply` → `subpackageMember/tixian/tixian` does not exist in the MP. See §1.3.

So **page coverage is essentially complete**. The gaps are inside pages (depth, real mechanisms, edge states) and in the app-only systems.

### 0.1 Excluded from the comparison (not player-facing)

| Excluded | Why |
|---|---|
| `pages/merchant/*` (28 of 29 pages; `merchant/apply` is covered as `merchant-intro`) | Merchant console. `merchant/index/index.wxml` uses `tabBar mode="merchant" activeKey="workbench"` and the title "登录后查看经营台". Also covers ledger, CRM, decor, AI-NPC, payout and team. |
| `pages/coop/*` (6 pages) | B2B co-op invitations between topic publishers, merchants and clubs (`coop/invite/index.js:2-4`, "type0 主题发布者→商家 / type1 商家→俱乐部"). Also covers finance and settlement. |
| `pages/activity/official-inbox`, `official-mine`, `official-organizer` | Organiser side of official events: role invites accepted or declined via `/api/official/v2/party-inbox` (`official-inbox/index.js:62,95-105`), "我发布的" with broadcast stats (`official-mine/index.js:94-198`), and the publish/pause console gated by `publish-check` (`official-organizer/index.js:1-5,187`). |
| `subpackageMember/coupon/coupon` | The merchant's own published coupons: `/api/coupon/mypublishlist` (`coupon.js:166`), stop issuing `/api/coupon/stop` (`:266`). Non-merchants are redirected to the wallet (`:201-212`). |
| `pages/playkit/index/index`, `pages/publishkit/index/index` | Subpackage placeholder pages. The source says "分包占位页…没有任何入口指向这一页" (`playkit/index/index.js:1-4`; `publishkit/index/index.js:1-3`). |
| `pages/topic/catalog/index` | A redirect shell. Collections were taken offline on 2026-11-17 (`catalog/index.js:1-3`). |
| Club organiser pages (`club/workbench`, `customers`, `customer-detail`, `settlement`, `payout-receiver`, `event-ops`, `governance`, `topic-detail`, `topic-story`, `checkin-detail`, `roles`, `notify`, `group-code`) and creator pages (`publish/*`, `subpackageA/myproject`, `assetcenter/*`) | Not player-facing. The prototype covers all of them anyway (they appear in the inventory with 2–14 states each), so they are only noted, not audited in depth. |

### 0.2 MP player features with no prototype page at all (§2 of the brief)

**None at page level.** Every player-facing MP page has a prototype page. The closest things to "missing features" are sub-features with no screen anywhere in the prototype:

| MP feature | MP evidence | Prototype status |
|---|---|---|
| **Theme play history (通关记录)**: past runs of a topic, reopening the run report | `pages/topic/index/index.wxml:578` (`cy-theme-records`); `utils/theme-records.js:26-40` → `subpackageJourney/pages/report` | No entry point; `journey-report` is not reachable from `topic-detail` |
| **Door-code / QR entry** to start play at a venue | `pages/index/index.js:540-580` (`/api/play/scan-entry`) | No scan entry anywhere |
| **Inviter capture** (referral attribution) | `pages/index/index.js:620-631` (`/api/user/setInviter`); referral credential in topic share path `pages/topic/index/index.js:2936-2965` | Not modelled |
| **Roam crash recovery** ("continue your last roam?") | `pages/roam/index.js:1654-1859` (`recoverRoam`) | Not modelled |
| **Nearby runners / presence layer** on the roam map, with say-hi DM | `pages/roam/index.js:2862-2995`, `:652-668`; privacy toggle `:5672-5728` | Not modelled |
| **POI discover reward chooser** (coupon / task / exploration day) and timed pace challenge | `pages/roam/index.js:4478-4552`, `:4738-4790`, `:4427-4470` | Not modelled |
| **Official-event overlay during roaming** (mission pins, arrival verify, task list) | `pages/roam/index.js:1935-2083`; `scene-roam-task-list` (`/api/official/active-for-roam`) | Passport tile only (`PROTO/roam-journey/passport.js:95`) |
| **Team-leader console in play** (start, unlock chapter, release station, verify member ticket, broadcast, group settle) and team trail | `pages/play/index.js:6380-6640` (`/api/club/lead/*`), `:6040-6115` (`/api/team/trail/*`) | Static `peers` sheet only |
| **Companion seat tickets** (seats transferred by phone, shown with no QR) | `subpackageMember/signup/index.js:513-560`, `:301-310` | Not modelled |
| ~20 play kits | `pages/playkit/components/*` (47 directories) vs `KIT_ORDER` in `PROTO/gameplay/kits.js:166` (25 kits) | Missing: ballshake, barter, blindtaste, compare, dailysign, diyname, hidden, mixer, musiccorner, objectcard, predict, pricepair, profile, quiethold, shout, silentorder, slowtask, steps, timewindow, scratch, album |

---

## 1. Player-facing MP pages → prototype: what is missing or shallower

Legend: **=** parity · **≈** present but shallower · **✗** missing · **+** prototype adds something the MP doesn't have · **!** contradicts the MP.

### 1.1 Discovery, themes, templates, activities

**`pages/index/index` → `home`, `home-feed`** (`PROTO/core/roots.js`, `home-search/feed.js`)
- **=** City by GPS with reverse geocode, consent and `openSetting` fallback, and a 20-city dropdown (`index.js:1832-1936`; `utils/index/home-city-location.js`). The prototype has the `locate` state and `city-picker`.
- **=** Rails for recommended, nearby and upcoming (`index.js:932-968`), the feed with pull-to-refresh and pagination (`wxml:17,226`; `index.js:901,1697`), address → map (`index.js:1904`), and the xmas, promo and splash states.
- **✗** Hero video carousel. It uses two alternating layers and is turned off on 2g/3g (`index.js:43-44,1210`).
- **✗** QR door-code entry and inviter capture (see §0.2).
- **≈** Topic and activity sharing (`onShareAppMessage`, `index.js:1324`). The prototype only has the generic share sheet, whose 生成海报 option is a toast (`PROTO/../data.js:57`).
- **!** The 我的票夹 menu item goes to `/pages/topic/tickets` (the editorial city-topic stack) in the MP (`index.js:1374`). The prototype sends it to `ticket-wallet` (`roots.js:16`), so `topic-tickets` is only reachable from the creator view (`topic-template/projects.js:485`).

**`pages/search2/index`, `search2/result` → `search`, `search-results`** **=**
- Search history (max 10), hot keys, categories (`/api/category/list`), and the date/price/sort filter (`search2/index.js:156-162,488`).
- Unified results with type tabs (`result/index.js:182,330`).
- The prototype adds `club-denied` and `load-more-error` states.

**`pages/searchmap/index` → `search-map`**
- **=** Activity markers, callouts, the location-explanation modal and `openSetting` (`searchmap/index.js:460-567`).
- **✗** "Search this area": the MP re-queries on `onRegionChange` after a drag or zoom (`:428-434`). The prototype only pans an SVG (`search.js:160-166`).
- **≈** Merchant node layer from `/api/city/nodes`, with BYCLICK callouts, a category sheet and tag/role inputs (`:606-644`). The prototype shows fixed points.

**`pages/topic/index/index` → `topic-detail`** (`topic-template/topic.js:609`)
- **=** Gallery, favourite (`/api/topic/like`, `:678`), 详情/剧情/路线 tabs, the session/ticket buy sheet including the self-play pass (`:1009-1094`), reviews with spoilers, report, team count (`/api/team/nearby`), cast/NPC (`/api/ai/npc/profile`), prep sheet, route map, and the sold-out/ended/applied banners.
- **✗** Theme play history (`wxml:578`).
- **≈** Share card. The MP has a topic card with a route strip and topic code (`openShareCard`, `:646-647`), a referral credential, and `onShareTimeline` (`:2936-2965`). The prototype uses the generic sheet.
- **≈** Per-station `wx.openLocation` (`:1238,2607`). The prototype only offers "查看路线地图".

**`pages/topic/tickets/index` → `topic-tickets`**: **=** as a page, but players can't reach it (see above).

**`pages/template/index` → `template`**
- **!** In the MP the player view is the template shelf. The publish FAB shows only when `isMerchant && canManageMerchantProjects`, and the bell opens IM (`template/index.wxml:28-38`; `index.js:204`).
- The prototype root is a separate list. It shows `+` to everyone, and its bell goes to `notifications` (`roots.js:128-166`). `template-shelf` is only reached through scene chips in template detail (`template.js:497,516`).

**`pages/templatedetail/*` → `template-detail`, `topic-preview`, `topic-template-detail`** **=**
- Preview trial, capability chips (`/api/v1/community/capabilities`, `templatedetail.js:321`), report (`:345-352`), share (`:539`).
- Owner states: mine, off-shelf, rejected.

**`pages/activity/detail/index` → `activity-detail`**
- **=** Ticket select, open location, linked topic, review composer with up to 9 images, share, and owner cancel (`subpackageMember/components/cy/scene-play-activity-detail/index.js:233-637`). The prototype adds waitlist dialogs.
- **✗** The "暂不能取消" blocked state from the `cancel_preview` pre-check.

**`pages/activity/official-detail/index` → `official-detail`** (`ticketing-a/activity.js:197-232`)
- **=** Missions, leaderboard, rewards, share.
- **✗** Collective progress "全城已点亮 x/threshold" (`official-detail/index.wxml:170-178`).
- **✗** Safety consent check before signup (`wxml:180-183`).
- **✗** Meeting point and check-in block (`wxml:89-90`).
- **≈** Live countdown (`index.js:414`). The prototype's "还剩 20 天" is static.

**`pages/activity/list/index` → `activity-list`**
- **=** Tabs and search (`list/index.js:59,164-243`).
- **!** The 邀约 button pushes `official-inbox`, which has no page: a dead tap (`PROTO/home-search/feed.js:139`). In the MP this is an organiser link gated by `/api/official/can-publish`.

**`pages/square/detail` → `post-detail`/`square`; `pages/mylike/mylike` → `my-likes`** **=**
- Follow, like, bookmark, report, delete, comment/reply, edit (`square/detail/index.js:218-1194`; `mylike.js:26-839`).
- **✗** The play/remix reference card on posts. See §1.5.

### 1.2 Buying and wallet

**`pages/activity/baoming/baoming` → `checkout`** (`ticketing-a/checkout.js`). The MP page is 2,392 lines.
- **=** Ticket-type sheet (`:826-880`), points toggle, promo code with animation (`:1225-1300`), participants via `pages/address?mode=participant` (`:443-672`), `wx.requestPayment` (`:1764`) with the "may have been charged" verification sheet (`:2136`), waitlist join/cancel/offer (`/api/club/event-ops/waitlist/*`, `:935-1110`), and the non-refundable confirmation.
- **≈** Server quote `/api/registration/quote` (`:1347`). This is the source of the total, the points deduction and the `quoteSign`. The prototype computes the total locally and has no "quote refused" state.
- **✗** Club-member discount row (`baoming.wxml:168`).
- **✗** Family-ticket child-age picker, which blocks ordering (`:1916`; `utils/family-ticket.js`).
- **✗** The 50%-refund confirmation (`refundPercentNow`, `:1921-1958`).
- **✗** Payment-readiness pre-check (`/api/registration/payment-readiness`, `:2248`).
- **✗** Recovery states: pending-order redirect (`:2335`), `price_changed` (`:2097`), expired-order rebuild (`:2266-2287`), cancel the unpaid order to release stock (`:2291`).
- **✗** Host request "请求主持" (`:1079`; `wxml:230-245`) and the host-share consent checkbox (`:368`).
- **+ / !** The prototype has a quantity stepper (max 5) and a coupon picker. The MP books exactly one ticket per order and has no coupon picker at checkout (no `quantity` field), so these have no backend contract.

**`subpackageMember/signup/index` → `ticket-wallet`** (+ app-only `ticket-detail`)
- **=** Unified deck, flip to a dynamic QR with refresh (`/api/verify/dyncode/issue`, `:414-432`), status gating, start game, my team (`/api/team/my`), focus deep link.
- **✗** Companion seat tickets (`:513-560`).
- **+** `ticket-detail` adds a full-screen QR, brightness, an offline code, Apple Wallet and landscape.

**`subpackageMember/order`, `orderinfo` → `order-list`, `order-detail`, `refund`** (components `scene-member-order-history`, `scene-member-order-detail`)
- **=** 9 tabs, team creation, marketing consent, copy order number, invoice eligibility, completion/follow/revisit block.
- **≈** The MP has pay and cancel/refund actions from the list (`scene-member-order-history/index.js:426,463-498`). The prototype has these on the detail page only.
- **≈** WeChat virtual payment path (`utils/checkout/selfplay-xpay-pay.js`). This becomes StoreKit/Apple Pay in the app, so it is a decision, not a copy.
- **≈** Meeting point `wx.openLocation` (`scene-member-order-detail/index.js:605`). The prototype shows a row only.
- **+** The prototype `refund` page adds a reason list and an amounts breakdown that the MP flow doesn't have (the MP uses a single confirm modal, `:617-690`).

**`subpackageMember/coupon-wallet`, `coupon-qr` → `coupon-wallet`, `coupon-detail`**
- **=** Tabs, QR token with countdown, status polling, vibration on redeem (`coupon-qr/index.js:245,395,436-491`).
- **✗** Navigate to the issuing store (`scene-game-coupon-wallet`, `:67-70,176`).

**`subpackageMember/market/*`, `subpackagePass/reveal` → `market*`, `pass-reveal`**
- **=** Passes/orders/gifts tabs, quote/requote, self/gift switch, cash/points, unlock overlay, gift claim and redeem code, membership plans, refund-rejected, library.
- **✗** Two-person/squad pass: "invite companions" after unlock (`market/pass/index.js:221-226`).
- **✗** Activity-bound products routed to checkout (`:233-238`).
- **✗** Unsent-gift guard: "离开后无法再次发送领取链接" (`:241-247`). Without it, a paid gift link can be lost.
- **✗** Pending-confirmation branch on membership (`membership/index.js:131`).
- **≈** `pass-reveal` lacks the play-once-per-user rule (`pass_reveal_seen_v1`) and the reduced-motion end state (`subpackagePass/reveal/index.js:13-46`).

**`subpackageMember/mycanyu`, `mycanyuinfo` → `participation-list`, `participation-detail`**
- The list is **=**.
- **✗** In the detail (`scene-member-participation-detail`): scan-to-verify with `wx.scanCode` (`:276-290`), character/score results (`:229-230`), cancel participation (`:581`), modify registration (`:671`), contact customer service.

**Points and withdrawals → `points-history`, `withdraw-history`, `withdraw-apply`**
- `points-history` and `withdraw-history` are **=**.
- **!** `withdraw-apply` is a bank-card form with fees and "submitted" (`PROTO/ticketing-b/wallet.js:120-165`). The MP policy, decided 2026-11-26, is the opposite: withdrawals open a "联系平台客服提现" layer and never call `/api/withdrawal/create` (`utils/withdraw-cs.js:2-3`).

**Invoice pages, `myinvite`, `address`/`addressinfo`**: **=** as far as checked.

### 1.3 Playing

**`pages/play/index` → `play-session`, `play-kit`** (`gameplay/play-session.js`, `kits.js`). The MP page is about 880 KB.

| MP feature (evidence) | Prototype |
|---|---|
| GPS arrival: 300 m start radius with up to 200 m accuracy slack, 300–500 m visit radius, 50 m highlight (`utils/arrival-radius.js:13-19`); `wx.onLocationChange` auto-arrive (`index.js:6121-6214`); `/api/play/arrive`, `/api/play/checkin` (`:7002,7070`) | Simulated; no distance, accuracy or too-far UI |
| Arrival guard, reason codes and appeal (`:6950-7060`, `/api/audit/guard/appeal`) | ✗ |
| QR arrival and evidence (`scanArrive` `:6914`, `scanPlayerTaskEvidence` `:3634`) | Toast |
| Photo tasks with AI judging and consent (`:7687-7702,9064-9153`, `cy-ai-score-card`) | ≈ stock image, no score card |
| Paid hint, reveal, mistake cooldown (`:7864-7968`; `utils/mistake-cooldown.js`) | ≈ hints sheet only |
| Chapter video, tilt chapter-flip (`onDeviceMotionChange`), story variables (`:5026-5087,8711-8768`) | ≈ chapters present, no video/tilt/branching |
| AI shop NPC, hold-to-talk voice + TTS (`:2437-2611`, `/api/ai/npc/shop-chat`, `voice-chat`) | ≈ canned text |
| Floating companion and GPS "途中彩蛋" bubbles (`cy-play-companion`, `:6636`) | ✗ |
| Per-player role cards (`/api/play/encounter`, `:554`) | ≈ cast sheet |
| Team leader console and team trail (`:6040-6640`) | ✗ |
| BGM, station music, narration, ducking, preload (`:4579-4733`) | ≈ toggles |
| Face-down "三十秒留白" ritual (`wx.onAccelerometerChange`, `:4156-4216`) | ✗ |
| WeRun steps (`:3949,9398`) | ≈ taps count down |
| Run persist, restore and sync, hold-to-end (`:1382-1611`) | ≈ pause toast |
| Coupon reveal, medal screen, card-pack (`:8265,10669,1664-1862`) | ≈ |
| Ending, settlement, report (`:9612-10813`) | = |
| Canvas share poster, save to album, `showShareImageMenu` (`:10378-10473`) | ✗ static sheet |
| Unknown-result readback on flaky network (`:7135-7237`) | ✗ in play (merchant has it) |
| Kits: 47 in MP vs 25 in the prototype; real compass (`onCompassChange`), accelerometer, microphone | ≈ / ✗ (§0.2) |

**`pages/play/merchant/index` → `play-merchant`**
- **=** Arrive → proof photo → verify code, consent with revoke, unknown-result states (`merchant/index.js:303-603`).
- **≈** The rate sheet is a generic 5-star review, not the MP's safety-feeling rating (`components/safety-rating-sheet`).

**`pages/play/poi-challenge/index` → `poi-challenge`**: **=** Photo, quiz, medal, repeat, too-far (`poi-challenge/index.js:18,146-150`). Only the GPS is simulated.

**`pages/play/circle/index` → `play-circle`**: The MP page is a retired compatibility shell (`circle/index.js:2-4`). The prototype redirect is acceptable.

**`subpackageMember/free-explore` → `free-explore`**: **=** Catalog, reservation, refund quote, reviews (`free-explore/index.js:164-386`). Merchant swap and the monthly waiver are thin (`:248-340`).

**`subpackageJourney/pages/xmas`, `xmas/city` → `xmas-intro`, `xmas-hunt`**
- **≈** The MP hunt runs inside `pages/play`, with a canvas finale poster and save to album.
- The prototype's `xm-arrive` is a timer (`xmas.js:79`), and its "保存到相册" has no generated card.

### 1.4 Free roaming, collection, progression

**`pages/roam/index` → `roam`, `roam-start`, `roam-session`, `roam-map`, `roam-passport`** (`roam-journey/roam.js`, `passport.js`)
- **≈** Tracking. The MP uses live GPS with `onLocationChange`, keep-screen-on and background updates (`index.js:3939-3970`; `utils/location/bg-tracker.js:157-162`). The prototype walks a scripted route and has no background-permission state.
- **≈** Fog. The MP uses geohash-7 tiles of about 153 m, batched to `/api/roam/reveal` with tile paging and a fog-off toggle (`:63,1392,1881-1895,3385-3660,924`). The prototype lights 24 fixed districts.
- **≈** Mist v2 rules (`subpackageRoam/utils/mist-v2.js:17-48`): 20 m band, 170 m glow, 2800 m² loops, tiers 10/35/60/90, a 7 m/s no-pickup rule, lamps, 16 finds per district. `city-fog` has the walk/riddle/pocket/settle loop, but no lamps and no fast-mode rule.
- **=** Check-in → stamp effect (`:4208,4552-4738`). It is simplified: a confirmation dialog instead of hold-to-end.
- **✗** City sticker kind (`:632-651`).
- **✗** Discover-reward chooser and timed challenge.
- **✗** Nearby runners/presence with say-hi and the privacy toggle.
- **✗** AI NPC events (`/api/ai/npc/*`, `:292-299`).
- **✗** Map weather and atmosphere entry (`roam/index.json`).
- **✗** Official-event overlay and task list.
- **✗** Crash recovery.
- **≈** Share. The MP has a poster, square post, visibility and tint options (`:5036-5520`). The prototype has a single `sharecard` sheet (`roam.js:95`).

**`subpackageRoam/*`**
- **=** history, session/`roam-record` (the poster is shallower), official-routes and official-route, citynode-code, my-teams.
- **=** `city-stamp` (`/api/roam/stamp/create`, `/exchange`), except the sticker kind (`citystamp/index.js:98-109`).
- **≈** `poi-detail`: scan verification is barely modelled (`scene-roam-poi-detail/index.js:478-590`).
- **≈** `roam-nearby`. The MP page (`nearby/index.js`, about 95 KB) has applicant handling (`:712-790`), in-place POI photo challenge (`:1080-1110`), inline reviews (`:1140-1165`) and team report (`:1200`). The prototype has none of these.

**`subpackageP3/*`**: growth, leaderboard, stamp-camera, stamp-album, badge-wall, badge-3d and object-cards are all **=**. Notes:
- **!** `leaderboard` always pins "me". The MP pins only when the user is not already listed (`leaderboard/view-model.js`).
- **+** `badge-3d` adds share and save, which the MP page doesn't have.
- Duplicate ids: `badges` and `p3-badge-wall`, `badge-3d` and `p3-badge-3d`.
- Neither the MP nor the prototype has an EXP-to-next-level bar.

**`subpackageTools/*`, `character`, `orient-score`, `subpackageJourney/*`, `pages/team/*`, `video-bounty`**: **=**. `tools-monthly-recap` has no share in either.

**Retention mechanics**
- The MP's only streak is `streakDays` 连续探索 on the profile (`subpackageMember/components/cy/profile/index.wxml:75`). The prototype has no streak.
- Neither has daily tasks.
- The MP's roam-recall notification template is empty (`utils/subscribe.js:21`). Configured subscribe templates are signup success, activity start and refund (`utils/subscribe.js:13-16`).

### 1.5 Social, clubs, me, messaging

**`pages/talent/list/index` → `clubs`, `post-feed`, `club-mine`**
- **≈** The MP club list is one ordered list: mine → joined → same city (`index.wxml`, UI-19). The prototype uses a 推荐/我加入的/附近 segmented control. `club-mine` matches the MP.
- **✗** Post play-reference card (试玩 / 看看模板 / 改编) from `components/cy/feed-play-card`, plus the `remix` event. This is the MP's post → play bridge. The prototype's `th2-link` renders ads only (`channel/threads.js:209`).
- **≈** The feed ⋯ 举报/屏蔽 options are toast-only (`threads.js:254`).
- **≈** Sellable 通票 store card (`goStore`). The prototype only has a sponsored ad.

**`pages/club/detail` → `club-detail`, `club-members`**: **=** Join (open or approval with a ≤60-character note), welcome, quit, contribution board 综合/里程/完成用时 (`/api/club/leaderboard`), pin/edit/history posts, event report, scan check-in, open settings (`club/detail/index.js:18-20,586,1186,2796-3106,3770-4017`).
- **≈** Post and comment report has no reason picker (`clubs-a/detail.js:237-239`).
- **✗ (app-only link)** No 进入频道 from a club to its channel (`detail.js:286` is the only `channel-chat` push).

**Member-side club pages**: `club/badges`, `apply`, `create`, `edit`, `enroll`, `join-requests` are all **=**. The `club-edit` transfer-owner link is not visible.

**`subpackageB/pages/im/list`, `im/chat` → `im-list`, `im-chat`**
- **=** Inbox/outbox, swipe read/mute/delete (`list/index.wxml:116-123`), image/location/route-card messages (`chat/index.js:827`), resend (`:597,723`), block, report, the system assistant conversation.
- **+** The prototype adds recall, reactions, emoji, voice and search.
- **✗** No "new message" entry: a DM can only be started from a profile. The MP removed 1v1 发消息 for WeChat review (`subpackageMember/components/cy/profile/index.wxml:111`), so the app is free to restore it.

**`pages/member/index/index` (→ `cy-profile`) → `me`**
- **≈** Shallower than the MP profile (`subpackageMember/components/cy/profile`). Missing:
  - the 帖文 tab and inline composer;
  - the points and overall-rank card;
  - 收集册 stacks for 勋章/邮票/藏品 (`index.wxml:331-353`);
  - 邀请好友 with player code (`/api/user/player-code`);
  - coupons, balance, hero background, share profile;
  - `streakDays`.
- The prototype QR sheet is static.

**`pages/userinfo` → `friend-profile`, `user-profile`**
- **=** Both prototype ids map to one MP route, so they risk drifting apart.
- **+** DM and block.

**`pages/gerenziliao` → `profile-edit`**: **✗** Nickname check and suggestions (`/api/user/nickname/check|suggest`).

**`pages/shezhi/*`, privacy, agreement, deregister, report/appeal/complaint pages**: **=**.
- The app adds notification toggles.
- **✗** Blocked-users list, DM/post-visibility privacy, per-type social push preferences.

**Login.**
- **≈** The MP `app.ensureLoginFor(reason, resume)` (`app.js:282`) resumes the interrupted action.
- The prototype `login` always lands on 我的 (`roots.js:205`).

---

## 3. App-only prototype features: are the flows complete?

| Feature (proto id / file) | Loop | Status |
|---|---|---|
| **City Monopoly** (`monopoly`, `gameplay/monopoly.js`). No MP counterpart: grep `monopoly`/`大富翁` finds nothing in MP pages, subpackages, components or utils. | Claim (photo + timer) → toll → d20 challenge → chance → upgrade/shield → my shops / rent ledger → season goals | **Partial.** No season end, final ranking, rewards or share card. Claim is timed, not GPS. |
| **City Fog** (`city-fog`) | Walk → street done/loop → riddles → pocket → check-in → settle (streets, city %, loops) → share | **Complete in UI.** Rules diverge from MP Mist v2 (no lamps, no 7 m/s rule, district model). Share is static. |
| **Orienteering** (`orienteering` → `orient-score`) | Not started → running timer → checkpoint punch → pause → done (time bonus, rank) → score/appeal → board → share | **Complete in UI.** Punch is a tap. The MP backend exists (`/api/play/orient/session/*` in `pages/play/index.js`). |
| **Theme picker / editor** (`theme-picker`, `theme-editor`) | Pick theme → edit look → save | Settings flow; save has no destination. |
| **Roam start / session / map / passport** | Start (safety sheet) → session (layers, POI, sharecard) → map → passport stats | Complete as a shell. Missing the MP mechanics listed in §1.4. |
| **Channels** (`channel`, `channel-create`, `channel-info`, `channel-chat`) | Create (name, colour, club link, invite, sensitive-word failure) → chat (14 states, mentions, notice, roster, voice) → manage (rename, nick, notice, members, mute, clear) → leave | **Mostly complete.** Gaps: 解散 reuses leave (`channel-admin.js:122`); the 入群需要审核 toggle has no request queue; no owner transfer; no "dissolved" state for members. |
| **Discord-style servers** (`dc-*`, `channel/discord.js`, `discord2.js`) | Server create (3 steps) / join by code → channels and categories → events and calendar → search → leave | **Partial.** `dc-roles` has one state with create/edit as toasts (`discord2.js:646-650`). `dc-notify` settings are toasts (`:628`). Voice-channel join is a toast. No server delete, moderation queue or mod log. |
| **Post compose** (`post-compose`) | Draft → attach activity/topic/club → 4 visibility levels → submit/review/fail | Complete. Image/GIF in the reply bar are toasts (`threads.js:102-103`). |
| **Notifications** (`notifications`, `home-search/social.js:139-175`) | Tabs, mark read, delete, settings | **UI complete, no data source.** The MP has no notification API; its bell opens IM (`/api/im/conversations`). Notifications are also split across `notifications`, `dc-notify` and the IM system conversation. |
| **City picker** (`city-picker`) | Search, locate, recent, hot, A–Z | Complete. Copy conflict: "20 座城市" vs "40 多个城市" (`search.js:189,204`); the MP has 20. |
| **Topic list** (`topic-list`) | Category filter, empty, refresh, offline | Complete but static (no pagination or sort). |
| **Checkout success, ticket detail** | Calendar, ticket stub, full-screen QR, brightness, Apple Wallet, offline code | Complete. These are native wins. |
| **Team create, follow list** | Activity + size → team; follow/回关/unfollow confirm | Complete. |

---

## 4. Top 25 feature improvements (prioritised)

Sizes: S ≈ ≤ 2 days, M ≈ 1 week, L ≈ 2+ weeks for the native build including backend wiring.

### P0: core loop works for real and can be trusted

| # | What | Why (player value) | Proto page | Size |
|---|---|---|---|---|
| 1 | **Real arrival engine.** CoreLocation with the MP thresholds (300 m start + accuracy slack, 300–500 m visit, 50 m highlight), distance/accuracy pill, too-far refusal, arrival guard and appeal (`utils/arrival-radius.js:13-19`; `pages/play/index.js:6121-7060`) | Arrival is the core trust moment of every route; today it is a timer | `play-session`, `xmas-hunt`, `orienteering`, `poi-challenge` | L |
| 2 | **Real roam tracking + tile fog.** Geohash-7 reveal batched to `/api/roam/reveal`, background location with a permission state and Live Activity, keep-awake (`pages/roam/index.js:63,1881-1895,3939-3970`; `utils/location/bg-tracker.js`) | City % and the passport only mean something with real coverage | `roam-session`, `roam-passport`, `city-fog` | L |
| 3 | **Native QR scan + camera proof with AI score feedback** (scan arrival/evidence, photo consent, 参考分 card, retake; `pages/play/index.js:3634,6914,7687-7702,9064-9153`) | Players see why a photo passed; QR is the fallback when GPS fails | `play-session`, `play-kit`, `play-merchant`, `participation-detail`, `poi-detail` | M |
| 4 | **Fix withdraw-apply to the MP policy.** A customer-service layer, no bank form or submit (`utils/withdraw-cs.js:2-3`) | Today it promises a payout the platform doesn't make | `withdraw-apply` | S |
| 5 | **Checkout server-truth states.** Server quote, payment-readiness, quote refused, price changed, existing pending order → go to it, 50%-refund confirm, cancel unpaid; decide on the stepper/coupon picker (`baoming.js:1347,1921-2335`) | Prevents double orders, dead taps and wrong totals at the money moment | `checkout` | M |
| 6 | **Roam crash recovery + run persistence in play** ("continue your last roam/run?"; `pages/roam/index.js:1654-1859`; `pages/play/index.js:1382-1611`) | iOS kills background apps; long walks must not be lost | `roam-start`, `roam-session`, `play-session` | S |
| 7 | **Unknown-result readback in play** ("结果待确认" + retry for arrive/answer; `pages/play/index.js:7135-7237`) | Avoids false "wrong answer" or lost check-ins on bad networks | `play-session` | S |
| 8 | **Push notifications for the configured MP reminders** (signup success, activity start, refund; `utils/subscribe.js:13-16`) plus roam recall, with a single notifications inbox and data source | The main retention lever; the prototype page has no backend and is split three ways | `notifications`, `settings` | M |

### P1: deepen the loops

| # | What | Why | Proto page | Size |
|---|---|---|---|---|
| 9 | **Team leader console + team trail** (start, unlock chapter, release station, verify tickets, broadcast, group settle; `pages/play/index.js:6040-6640`) | Club-organised group runs can't operate without it | `play-session` (tools) | L |
| 10 | **Generated share posters.** Finish card, topic card with route strip + topic code + referral, roam poster with visibility/tint/post to square, xmas finale; save to Photos (`pages/play/index.js:10378-10473`; `pages/topic/index/index.js:646,2936-2965`; `pages/roam/index.js:5036-5520`) | Organic growth; the referral credit already exists server-side | `play-session`, `topic-detail`, `roam-record`, `xmas-hunt`, `city-fog`, `official-detail` | M |
| 11 | **Nearby explorers layer.** Presence dots, runner card, say-hi DM, "who lit what %", privacy toggle (`pages/roam/index.js:652-668,2862-2995,5672-5728`) | The MP's main social hook on the map; makes the city feel alive | `roam-session`, `roam-map` | M |
| 12 | **Discover-reward chooser + timed challenge** after check-in (`pages/roam/index.js:4427-4552,4738-4790`) | Immediate payoff for walking; bridges roaming to merchants | `roam-session` | M |
| 13 | **City Monopoly season close.** Season-end ranking, rewards, share card | Completes the loop of the app's flagship app-only game | `monopoly` | M |
| 14 | **Companion seat tickets + squad-pass invite** (`subpackageMember/signup/index.js:513-560`; `market/pass/index.js:221-226`) | Friends who were given a seat can't see or use it otherwise | `ticket-wallet`, `market-pass` | M |
| 15 | **Post play-reference card** (试玩 / 看看模板 / 改编; `components/cy/feed-play-card`) | Turns the feed into a way into games (post → play) | `post-feed`, `post-detail` | M |
| 16 | **Bring 我的 to MP depth.** Posts tab + composer, points/rank card, 收集册 stacks, invite friends with player code, streak, share profile (`subpackageMember/components/cy/profile/index.wxml:75,331-353`) | The identity and retention hub is currently thinner than the MP | `me` | M |
| 17 | **Official-event depth.** Collective progress, safety consent before signup, live countdown, meeting/check-in, and the in-roam overlay + task list (`official-detail/index.wxml:89-90,170-183`; `pages/roam/index.js:1935-2083`) | Group goals and legal consent parity; ties roaming to live events | `official-detail`, `roam-session` | M |
| 18 | **Port the sensor kits.** Compass, ballshake, shout/quiethold mic, steps via HealthKit, face-down ritual, chapter tilt-flip (`pages/playkit/components/*`; `pages/play/index.js:3949,4156-4216`) | Where a native app clearly beats the mini-program; restores about 20 missing kits | `play-kit`, `play-session` | M |
| 19 | **Participation detail actions.** Scan-to-verify, character/score result, cancel, modify registration, contact customer service (`scene-member-participation-detail/index.js:229-290,581,671`) | Core on-site and self-service actions | `participation-detail` | M |

### P2: polish, social completeness, retention extras

| # | What | Why | Proto page | Size |
|---|---|---|---|---|
| 20 | **Theme play history** on topic detail → read-only run report (`pages/topic/index/index.wxml:578`; `utils/theme-records.js`) | Replay value and pride | `topic-detail`, `journey-report` | S |
| 21 | **Streak + EXP-to-next-level bar** (`streakDays`) in growth and the passport | A visible daily/weekly reason to come back | `growth`, `roam-passport`, `me` | S |
| 22 | **Club ↔ channel link + channel moderation completeness.** 进入频道 on club detail; join requests queue; dissolved state; owner transfer; real `dc-roles`/`dc-notify` screens | Clubs and channels currently feel like two separate apps; removes toast dead ends | `club-detail`, `channel-info`, `dc-roles`, `dc-notify` | M |
| 23 | **Search map "search this area" + merchant node layer** (`pages/searchmap/index.js:428-434,606-644`) | Discovery that follows where the player is looking | `search-map` | M |
| 24 | **Entry and attribution.** In-app QR / universal link for door codes (`/api/play/scan-entry`), inviter capture, and login that resumes the pending action (`pages/index/index.js:540-631`; `app.js:282`) | One-scan start at venues; referral credit; no lost intent after sign-in | `home`, `login` | M |
| 25 | **Trust and dead-link cleanup.** One reason-based report sheet everywhere; blocked-users list and DM/post privacy; a "new message" entry in IM. Remove the dead 邀约 → `official-inbox` link; restore 我的票夹 → `topic-tickets`; merchant-only publish `+` on the template tab; fix the leaderboard pin-me rule; merge the duplicate ids (`badges`/`p3-badge-wall`, `badge-3d`/`p3-badge-3d`, `friend-profile`/`user-profile`); unsent-gift guard; play `pass-reveal` once only | Removes dead taps and inconsistencies players will hit | `post-feed`, `club-detail`, `settings`, `im-list`, `activity-list`, `home`, `template`, `leaderboard`, `market-pass`, `pass-reveal` | S each |

---

## Appendix: the prototype adds things the MP doesn't have (keep, but they need a backend decision)

- Checkout quantity stepper and coupon picker (MP: one ticket per order).
- Refund reason step and amount breakdown.
- `withdraw-apply` bank form. This contradicts the MP policy; see #4.
- `notifications` page (no MP API).
- IM recall, reactions and voice.
- `badge-3d` share/save.
- Apple Wallet and offline ticket code.
- DM and block on profiles.
