# 城印 Chein: ADA / HIG audit, round 2

*2026-12-11. Target: the HTML player prototype served at `http://127.0.0.1:8766/test.html?phone` (bundle of `app/proto`, now **201 pages**, up from 183). Device: iOS simulator `618846E7…` (iPhone 17, Safari), 402 pt wide. Criteria: `ADA-GAP.md` (top 20 and signature moments) plus the HIG.*

**Evidence:**
- **Contact sheets** in `ada/audit2/`:
  - Chinese: `sheet-zh-1…8.jpg` (58 shots in tour order) and `sheet-zh-states-1/2.jpg` (13 extra states).
  - English: `sheet-en-1…4.jpg` (25 shots) and `sheet-en-extra.jpg` (7 more pages).
  - `sheet-signature.jpg`: `&sealdemo` and `&di=team`.
- **Single shots** in `ada/audit2/shots/`. They are named `<lang>_<nn>_<page>[.state][_scroll].jpg`.
- **Static scans:**
  - Every page × every state was rendered through the real `__EN` dictionary in jsdom.
  - I also grepped CSS and JS for font sizes, radii, spacing, `backdrop-filter`, and push targets.
  - Headless Chromium is blocked by the sandbox, so there is no computed-layout scan. Layout findings come from the simulator screenshots.

**Method notes:**
- The tour lags one slot behind its schedule because the 3.7 MB bundle takes about 4.5 s to load. I relabelled every shot by what it actually shows.
- Three items were not captured: `collection-book:empty` was recaptured later; `settings` in English was recaptured in the extra set; `post-detail:comments-empty` looks the same as normal at the first scroll position.

**Counts:**
- 34 screens reviewed.
  - Verdicts: **4 ADA-ready (Chinese), 18 close, 12 needs work**.
- **71 concrete defects** in total:
  - 18 are P0 visible bugs.
  - 33 are P1 polish.
  - 20 are P2.
- ADA top-20: **1 done, 12 partial, 7 missing**.

> The biggest single regression is **English**. The dictionary approach replaces substrings, longest key first. Because it contains 144 one-character keys (天→Sky, 外→Outer, 家→Home, 一→One, 月/日→Month/Day…), any sentence that has no exact key is turned into word salad. A static render of every state finds **256 word-salad strings and 138 strings that still contain Chinese**. The worst offenders are `play-session`, `topic-detail`, `checkout`, `notifications`, `monopoly`, `me` and `collection-book`, where the seal glyphs themselves are "translated". `ADA-GAP` #8 is therefore not just open; it is visibly worse than in round 1.

---

## 1. Per-screen table

Notes on locations:
- "y≈" values are pt from the top of the 874-pt phone.
- **Shot** names the file in `audit2/shots/`.
- **zh** = Chinese; **en** = English.

| Screen | Verdict | Defects (location) |
|---|---|---|
| **home** | needs work | 1. **The mini-player covers content.** The 我的票夹 / "My tickets" heading is clipped under the 继续 mini-player at y≈600 (zh_00, en_00).<br>2. **Scrolled content runs under the status bar and Dynamic Island.** At @700 the hero list collides with "9:41" and the island pill, so "附近活动" / "Nearby" is half-hidden (zh_01, en_01). There is no scroll-edge effect.<br>3. A giant decorative glyph "夹" is clipped at x=0, y≈160, behind "CHEIN". It reads as a rendering glitch.<br>4. **en:** the English subtitles now duplicate the English titles ("Recommended themes EDITOR'S PICKS", "Start exploring START EXPLORING").<br>5. The loading state is a 5-bar skeleton under a fully rendered header; acceptable (zh_02). |
| **home-feed** | needs work | 1. **The tab bar and mini-player show on a pushed page.** They cover the theme carousel, and in en the "Street food hunter" text sits under the tab labels (zh_03, en_02).<br>2. The "主题 THEMES" / "Theme THEMES" label mixes languages and is redundant in en.<br>3. **The empty state changes the page.** The title switches to 附近活动 and the link to 官方活动, while the copy says "附近暂时没有主题" (zh_04).<br>4. **en:** "3 Sky后Start" and "ThemeCouldn't load list" (static scan); the date renders as "12Month13Day". |
| **roam** | close | 1. The white and green NO.01 route card is still a harsh opaque slab over the dark map (y≈575–795).<br>2. Map pins are 30×30 pt (`.roam-pin`), below 44.<br>3. **The avatar sits above the large title "漫游"** (top-left, y≈260). No other root page does this, so it is inconsistent.<br>4. The mini-player floats over the map and pins (y≈1430 in the raw shot). |
| **play-hub** | close | 1. Body copy on the photo cards has low contrast ("跟着主题故事…", grey on a bright postbox photo, y≈380).<br>2. **The buttons mix styles:** an orange filled 继续, white pills 开始 and 继续, and a white 继续 capsule in the 进行中 row.<br>3. **en:** "Chapter 3Clear" (missing space) and "6 HomeIn体验了 4 Home · 集到 4 stamps"; the history rows read "12Month9Day". |
| **fe-play** | close | 1. The orange "排队中，建议先去别家" badge covers the 第二章 chip and the 营业中 dot (y≈505). In en it covers "Chapter 2" and truncates "Open now" to "Open".<br>2. "Exploration node" (en) is machine-like.<br>3. The `:station` sheet is good. |
| **play-session** | needs work | 1. **The floating "边走边听" pill overlaps the story paragraph** (y≈1450 in the shot; `position:sticky` at `pages/gameplay/play-session.js:56`).<br>2. **en:** the story text is word salad, e.g. "两SpotPoorThree pts，YouAt Yongjia Road… 被One面墙拦住了" and "Today是SixMonthTen八Day…" (en_06). It is the worst page in the app (15 bad strings).<br>3. The en title falls back to a Times-like serif ("Yongjia Road red-brick corner"), while zh uses a sans/Song display face.<br>4. **The `:error` state is a bare card.** It has no icon or title ("加载失败，请重试"), and the nav has no title (zh_12). |
| **monopoly** | needs work | 1. **The status bar is invisible.** White "9:41" sits on a beige map with no scrim (zh_13, en_07).<br>2. Map labels are clipped at the screen edges: "福路面包" / "u Road面包" at x=0, "105 Hunan R" and "Plane Tree Bookst" at the right edge.<br>3. **Tile labels are about 9 px.**<br>4. **en:** "列表" is untranslated (top-right chip). |
| **monopoly:place** | needs work | 1. **en:** "还没有Main people", "In storePhoto check-in并Stop留 60 s，就归You", "Step行 1 min", "Claim shop价", "今Day到访", "Photo check-in · 占下这 shops" (en_08).<br>2. **zh:** the CTA hint "按住盖印" is about 10 px inside a 17 px button, and you cannot tell it is a hold gesture. |
| **city-fog** | needs work | 1. **Still opens on the "1.7%" stats list, not the fog map** (ADA #2).<br>2. **The big green 出发 button is generic.**<br>3. **en:** road names wrap ("Hunan / Road") and "Not / arrived" wraps onto two lines. The label column needs more width or a stacked layout (en_09).<br>4. **`:walking`:** the 信上三个谜 hint card and the 武康路 · 初见 pill overlap at y≈1075 (zh_x11). |
| **roam-session** | needs work | 1. **The "城市点亮" caption under the 15.5% ring overlaps the next glass button** (y≈310, right rail). In en this reads "City li[icon]up" (zh_17, en_10).<br>2. **en:** "限HourChallenge", "Bund Night Walk节", "列表", "River畔", "老Door".<br>3. **`:arrived`:** the check-in for the core moment is a small 打卡 pill with a ~9 px "按住盖印" hint (zh_x10). The signature moment is under-sized.<br>4. Three rows of stat glass sit over the map: content-layer glass, stacked. |
| **play-recap** | **ADA-ready** (zh) / close (en) | 1. Good: route replay, a 4-stat strip, start/end clipping on by default, and 重播.<br>2. **en:** the seal chips on the route truncate ("tamp", "Play" overflows the chip); "One只CatCafe" and "OverallNo. 2" in the history rows.<br>3. The stats differ between zh (2.0 km / 67 min) and en (1.0 / 34) for the same fixture. |
| **clubs** | close | 1. **The segmented-tab underline starts at x=0** and spans the full third. It is not inset to the 16 pt margin or the label width (y≈970).<br>2. **The mini-player covers the second card's meta** ("58 位成员" under the bar).<br>3. **At @600, a ghost "免费加入" / "Join for free" chip shows under the transparent nav** at top-left (zh_20, en_13).<br>4. The empty state says "附近还没有俱乐部" while the 推荐 tab is selected. |
| **club-detail** | needs work | 1. **The club name wraps badly:** "外滩夜行俱乐 / 部" (one orphan character). In en it becomes 4 lines, "Bund / Night / Walk / Club". The cause is the 频道 glass button inserted by `pages/clubs-a/zz-club3.js:70` (`.cz-chan`), which squeezes the title (zh_22, en_14).<br>2. **"退出" floats far right on the 公开加入 row** with no button styling. It is a destructive action shown as plain grey text.<br>3. **At @700, a strip of the cover image peeks under the compact nav** (y≈160–180).<br>4. **en `~tab=1`:** "12Month12Day 19:30 · Not started" (en_15); tab "Event" should be "Events"; "[Announcement] From December the meeting…".<br>5. The `:error` state is fine. |
| **post-feed** | close | 1. **At @900, a ghost "为你推荐" tab shows under the transparent nav** at top-left (zh_27).<br>2. **The FAB "+" sits on top of a post image** (y≈1300) with no avoidance.<br>3. **The mini-player covers the skeleton** in `:loading`. |
| **post-detail** | close | 1. **The nav title is "串文" while the tab is "帖文"**, two names for one object (`pages/channel/threads.js:352`).<br>2. "历史 · 举报" and "编辑 · 删除" are ~20 pt-high text links.<br>3. **en:** "405Sky前" and "Sat跟着「…」走了One整Sky". |
| **channel** | needs work | 1. **The mini-player covers the channel list:** the "语音" section header and its rows are hidden (y≈1380).<br>2. **A green "活动中" label is clipped under the avatar tab button** (bottom-right).<br>3. **en:** the server initial "圣" becomes "Holy" (round-1 leak still open).<br>4. The selection bars of the server rail touch x=0. |
| **channel-chat** | close | 1. **The 置顶公告 bar overlaps the first message header:** "群主·老陈 群主 今天 18:02" is half-covered (y≈200; `pages/channel/chat.js:80` `.channel-pinned`). The pinned bar also uses content-layer glass.<br>2. **en:** "记得带上 times'sClear卡".<br>3. The `:error` state is good. |
| **dc-events** | close | 1. The date chips "12日 19日 26日" are ~24 pt high.<br>2. The 活动邀请 card has dead space below its text.<br>3. **en:** "12Month12Day WeekSix · 19:30", "12Day", and "12 kmSlow骑，In途At…" (11 bad strings).<br>4. `:empty` is good. |
| **template** | close | 1. **The mini-player covers the first "全部主题" row** (y≈1340).<br>2. The 3D-emoji tab icons (主题 / 玩法) clash with the SF-style monochrome icons used everywhere else.<br>3. **en:** "1 games" (plural). |
| **topic-detail** | needs work | 1. **en:** "DOOR PLATE上'S YR PORTIONS" on the chapter card is **unchanged since round 1**. Also "消失'sBell tower", "1937 yr'sOne items清晨…", "Recent 12Month6Day".<br>2. **zh:** the stacked chapter cards are good. The 城市定向 tag and the page dots collide at y≈1310 (en_x05). |
| **publish-topic** | close | 1. **The bottom CTA (下一步, or 上一步 / 提交审核) floats over content with no bar material.** The help text shows above and below it (y≈690–740; `:failed`, zh_x07).<br>2. The 5-step progress tabs use 12 px labels.<br>3. **en:** "City Orienteering · In order · 3 chapters 6 stops，", "适合No. One times". |
| **publish-template** | close | 1. Same floating-CTA issue (the "扫码" option shows under 下一步).<br>2. The radio circles at the top-right of each card are ~24 pt targets. |
| **me** | needs work | 1. **The data contradicts itself.** The header says "Lv.1 城市探索者 · 连续探索 0 天" (`data.js:11`). The card says "Lv.6 城市探索者", with a 5-day check-in row (`pages/member/zz-opt.js:61`).<br>2. **The mini-player covers the 我的 / 成就 pane and the points row** (y≈600).<br>3. **At @700 the large-title nav "主页" sits on top of the 印章 / 徽章 / 明信片 artwork.** The nav band is transparent, so the title overlaps the images (zh_42).<br>4. **`:empty` looks the same as normal** (12 关注 / 34 粉丝 / Lv.6 still shown; zh_x02).<br>5. **en:** "Keep exploring 0 Sky"; the weekdays read "One Two Three Four Five Six Day"; "再 220 经验Upgrade"; and the page title "Home" clashes with the Home tab. |
| **settings** | **ADA-ready** | Clean inset-grouped list. Two nits: "城瘾玩法" uses the 城瘾 brand (see cross-cutting); en "My saved" reads awkwardly. |
| **profile-edit** | close | 1. "更换背景" is an 11 px chip (~24 pt).<br>2. The `:loading` skeleton is good.<br>3. The nickname "城瘾玩家" repeats the 城瘾 brand. |
| **ticket-wallet** | close | 1. The chips under the ticket (同行座位 1 / 邀请同行 / 按主题查看) are ~32 pt high.<br>2. **en:** "12 Sky内过期".<br>3. `:empty` is good. |
| **ticket-detail** | **ADA-ready** (zh) / needs work (en) | 1. **zh:** strong page. Nit: "二维码 27  s后自动刷新" has a stray space.<br>2. **en:** "QR code 28 s Auto-refreshes in" (the word order is broken because the sentence was split around the number); the three action buttons wrap to two lines ("Brighten / screen"); "Bund Origin" for 外滩源 (en_23). |
| **checkout** | close (zh) / needs work (en) | 1. **en:** the info banner is word salad: "每单 1 pcs票。 and 朋友OneFrom去：买「Duo ticket」或Pay后At Tickets walletIn…". Dates read "12Month12Day 19:30" and "Deadline 12Month12Day 18:00"; the title is "Settlement" (should be "Checkout").<br>2. **zh:** the red asterisk on 参与人信息 is a colour-only "required" cue. |
| **order-list** | close | 1. **en:** the action buttons wrap to 2 lines ("Cancel and / refund", "View / details", "Pay / now"); the "Amount paid：" label uses a full-width colon.<br>2. **zh:** good. |
| **notifications** | needs work | 1. **The push-prompt button "打开" wraps vertically into "打 / 开"** (y≈970). `.np-card` gives the button no `flex:0 0 auto` / `white-space:nowrap` (`pages/home-search/zz-discover.js:67/92`).<br>2. **en:** "Open推送，不错过Meetup time", "Signed up、EventStart and Refund progress会No. OneTime告诉You", "2 min前" / "18 min前". |
| **search** | **ADA-ready** | 1. **en:** the placeholder truncates ("…clubs, me") and the "City exploration" tile wraps; minor.<br>2. The `:error` inline row is good. |
| **city-picker** | close | 1. The A–Z index letters are ~9 px, blue, and ~14 pt tall each, which is far below 44 pt.<br>2. A "完成" button sits on a single-select picker that already commits on tap.<br>3. 杭州 appears in both 最近访问 and 热门城市. |
| **merchant-intro** | close | 1. **The hero is a stock photo of a smiling woman.** It is the only photographic person in an otherwise illustrated app, and the headline sits on her face.<br>2. **The brand reads "门店已在城瘾上线？"**<br>3. In `:step1`, the disabled 继续 is grey-on-grey with low contrast and no hint of what is missing. |
| **collection-book** | close (zh) / needs work (en) | 1. **zh:** the seal-red stamps on paper are the best visual identity in the app. The labels are 11 px.<br>2. **en:** **the seal glyphs are translated.** 外 becomes "Outer" and 四 becomes "Four" inside the seal, while 老 / 豫 / 武 stay Chinese (en_x07). The page title "Stamp" is singular.<br>3. `:empty` is good. |

---

## 2. Cross-cutting defects

| # | Defect | Evidence | Fix hint |
|---|---|---|---|
| C1 | **English word salad from 1-character dictionary keys** | `i18n.js`: `__EN` has 11,330 keys, of which **144 are single characters** (天→Sky, 外→Outer, 家→Home, 主→Main, 差→Poor, 圣→Holy, 一→One, 月→Month, 日→Day, 周→" wk"…) and 814 are two characters. The replacement is substring-based (`tr()` in `proto.js` near the `lang = 'en'` block). Static render of all 201 pages × all states: **256 salad strings and 138 strings with residual Chinese.** Worst pages: activity-detail 17, order-detail 17, play-session 15, topic-detail 13, play-recap 12, dc-events 11. | Never apply keys shorter than 3 characters inside longer runs. Translate whole strings only; if a text node has no full-string match, leave it in zh and log it. Add explicit full-sentence keys for story text. Add a CI check: render every state in en and fail on `/[一-鿿]/` or `/[a-z][A-Z]/`. |
| C2 | **Dates and times are not localised** | "12Month12Day", "WeekSix", "2 min前", "3 Sky前" on 9+ pages. | Store dates as data and format with `Intl.DateTimeFormat(lang)`; use `Intl.RelativeTimeFormat` for "x 分钟前". |
| C3 | **Plurals and number+unit** | "1 games", "6 HomeIn", "12 Sky内过期", "1 recent groups". | Use `Intl.PluralRules` plus per-unit keys. |
| C4 | **Seal and brand glyphs are translated** | collection-book "Outer" / "Four"; channel "Holy". | Mark glyph spans `translate="no"` (or `data-notr`) and skip them in `translateTree`. |
| C5 | **The floating mini-player covers content** | home, home-feed, clubs, post-feed (loading), template, channel, me, roam. It appears on *pushed* pages too (home-feed). | Give `.screen` a bottom inset equal to the tab bar plus the mini-player (≈ 150 pt). Hide the mini-player on pushed pages. Collapse it into the tab bar on scroll everywhere (this already works on home@700). |
| C6 | **No scroll-edge effect under the transparent nav and status bar** | Ghost "免费加入", "为你推荐" and cover strips under the nav (clubs@600, post-feed@900, club-detail@700). Hero text under the status bar (home@700). The large title sits over artwork (me@700). | Use the iOS 26 scroll edge effect: a 60 pt gradient blur/mask band behind the nav once `.screen.scrolled` is set. `.screen.scrolled>.nav::before` exists but is not applied on root large-title pages. |
| C7 | **The hidden offline banner peeks on every screen** | `.netbar` rests at `top:58px; transform:translate(-50%,-80px)`, leaving ~14 px visible above the status bar in every shot (text half-cut at y≈0). | Use `translate(-50%,-140%)` plus `visibility:hidden` / `opacity:0` when idle (`proto.css`, `.netbar`). |
| C8 | **Type scale sprawl and sub-12 px text** | 53 distinct font sizes (8 → 96 px, including 12.5, 12.8, 12.9, 13.5, 14.5, 15.5, 24.6). **167 declarations below 12 px**; top offenders are `topic-template/topic.js` (23), `roam-journey/_base.js` (16), `channel/discord.js` (8), `gameplay/zz-platform.js` (8). Map labels, seal labels and the "按住盖印" hint are ≈9–10 px. | Collapse to the 11 HIG text styles as CSS variables (`--t-caption2:11px` … `--t-largetitle:34px`) and multiply each by `--type-scale`. Lint for any font-size not drawn from the scale. |
| C9 | **Mixed corner radii** | 30+ distinct `border-radius` values (16:145, 14:125, 12:109, 18:100, 20:84, 10:76, 22, 15, 26, 7, 9, 17, 13, 21, 27, 29…). | Use the 4 radii in Apple's concentric system (cards 20 / inner 14 / controls ∞ capsule / thumbnails 10) and derive nested radii as outer − padding. |
| C10 | **Spacing scale off-grid** | Spacing values: 10 px (528), 6 (414), 14 (307), 18 (105), 22 (64), plus 3, 5, 7, 9, 11, 13. | Use a 4-pt grid (4/8/12/16/20/24/32) via tokens. 16 pt is the page gutter. |
| C11 | **Mixed button styles** | White pill (下一步, 付款, 开始入驻); orange filled 继续 (play-hub); green round 出发 (city-fog); yellow gradient 拍照打卡 (monopoly); blue filled 路线; text-only 退出. | Use one primary style per screen. Make the theme accent (seal red, see ADA #18) the primary, keep white as secondary, and keep green/yellow only inside game HUDs. |
| C12 | **Glass in the content layer** | 31 `backdrop-filter`s in `proto.css` and 152 in pages. Content-layer cases include `.ro-card`, `.roam-pin`, `.channel-pinned`, `.channel-rec`, `.tt5-mcard`, `.ticketing-b-team`, `.ticketing-a-badge`, `.fe-tile .chap`, `.dce .cov .when`, `.pf-game .tag`, `.clubs-a-quick button span`, `.home-city`, the roam-session stat tiles. | Remove the blur from scroll-with-content elements and use opaque `--elev` fills. Keep glass only on the nav, tab bar, mini-player, sheets and floating map controls. |
| C13 | **Overlapping fixed elements** | The 边走边听 pill over the story (play-session); the FAB over a post image (post-feed); the 置顶公告 bar over the first message (channel-chat); the ring caption over the rail button (roam-session); the hint card over the place pill (city-fog:walking); the seal demo's "到站，盖印" over the 开始探索 heading and the 漫游护照 13 枚 toast over the mini-player's play button (sheet-signature). | Give floating elements reserved insets; use a 20–35% scrim for modal moments (the seal). |
| C14 | **Touch targets under 44 pt** | `.chip` (12 px text, ~24 pt tall) used for taps on dc-events, monopoly, play-hub and profile-edit; `.roam-pin` 30×30; the city-picker index (~14 pt rows); text links 历史 / 举报 / 编辑 / 删除; radio circles on publish-template; the ticket-wallet bottom chips (~32 pt). | Use a min-height of 44 pt hit area; pad with `::after{inset:-10px}` where the visual must stay small. |
| C15 | **Colour-only meaning** | Required-field red asterisks (checkout, merchant-intro); 营业中 / 即将打烊 dots (fe-play); presence dots (channel); monopoly ownership rings. | Add a shape or text ("必填" label, a filled vs hollow dot plus the word). |
| C16 | **Brand inconsistency 城瘾 vs 城印** | 73 occurrences of 城瘾 against 94 of 城印 in the page sources ("城瘾Hub", "城瘾小助手", "城瘾玩家", "门店已在城瘾上线", settings "城瘾玩法"). en maps both to "Chein". | Owner decision needed; then do a global replace. |
| C17 | **Naming inconsistency** | 帖文 (tab) vs 串文 (post-detail title); 主页 / "Home" (me) vs 首页 / "Home" (tab); "Settlement" vs Checkout; "Club" tab vs "Clubs". | Keep a single glossary in `i18n.js`. |
| C18 | **Dead taps and links** | Only 1 unregistered push target: `club-ai-plan` (`pages/clubs-a/detail.js:151`, the 项目工具 → AI 策划 action sheet). It falls back to the "lane not landed" toast. No `undefined` / `NaN` / `null` / `[object` text in any rendered state (static scan), and none seen in the screenshots. | Add the page or remove the item. |
| C19 | **Live Activity behaviour** | The route activity is shown on every page. Its timer restarts at 0:00 whenever a game page is opened (home 42:01 → fe-play 0:03 → monopoly 0:02), and the 继续 mini-player switches to whatever game was last *viewed* (外滩夜行计划 → 徐汇梧桐区). The lead "320 m" never changes. | Only an explicit 开始 / 继续 should create or replace the active run; viewing a game page must not. |
| C20 | **Reduce Motion is still a kill switch** | `proto.css:307` sets every duration to 0.01 ms. The new `zz-ix.js` has a panel toggle and `reduce()` guards, which is good, but the global rule still deletes all transitions. | Replace with per-animation cross-fade alternatives, as ADA #4 asks. |
| C21 | **Art direction break** | merchant-intro uses a stock photo; template's tab icons are 3D emoji; the home hero has the clipped glyph. | Use the illustrated cover style and SF-style monochrome icons. |
| C22 | **Error states lack hierarchy** | play-session:error shows a plain sentence plus two pills with no icon or title, unlike `ui.error()` elsewhere (club-detail:error, channel-chat:error). | Use `ui.error({title, detail})` everywhere. |
| C23 | **Contrast on photos** | Grey body copy on play-hub cards, "58 位成员" counts on club covers, and the monopoly status bar on a beige map all fall below 4.5:1 to the eye. | Add a 35% bottom scrim on photo cards; use a dark status-bar scrim on light maps. |

---

## 3. ADA top-20 checklist

| # | Item | Status | Evidence |
|---|---|---|---|
| 1 | 落印 signature seal | **partial** | `P.seal` (`gameplay/zz-seal.js`) and the hold ring (`opt-play-arrive.js`) exist, and the paper-and-ink stamp looks right (sheet-signature). Gaps: the demo lands with no scrim and overlaps the 开始探索 text; the passport fly-in ends as a toast colliding with the mini-player; on roam-session:arrived the trigger is a small 打卡 pill with a ~9 px "按住盖印" hint. |
| 2 | Real fog, city as content | **partial** | roam uses a real OSM night map, and city-fog:walking shows a fog canvas over the map. But city-fog still *opens* on the 1.7% stat list (zh_15), and monopoly is a flat beige map. |
| 3 | Live Activity / Dynamic Island | **partial** (HTML done, native missing) | `core/zz-ix.js`: route/timer activity, banners for message/invite/team, expand and swipe. Timer reset and hijack bug (C19). |
| 4 | Accessibility baseline | **partial** | 733 `aria-label`s, an a11y motion toggle, and a type-scale hook in `zz-ix.js`. Still: 167 sub-12 px declarations, the global Reduce Motion kill, colour-only cues, and many sub-44 targets. Map list alternatives exist (列表 on monopoly and roam-session). |
| 5 | One floating glass layer | **partial** | The tab bar collapses and merges with the mini-player on scroll (home@700). But the mini-player still covers content on 8 screens and shows on pushed pages; content glass remains (C12). |
| 6 | Haptic vocabulary | **partial** | Haptic hooks in `gameplay/_common.js`, `city-fog.js`, `kits.js` and `play-session.js`. No 触感反馈 switch in settings and no visible haptic annotation overlay. |
| 7 | Walk recap artefact | **done** (HTML) | play-recap: route replay with 重播, a 4-stat strip, and 隐藏起终点 · 前后 150 米 on by default. Only en polish remains. |
| 8 | Localisation quality | **missing (regressed)** | C1–C4. The round-1 leaks are still present ("DOOR PLATE上'S YR PORTIONS", "Holy"), and there are 256 salad strings. |
| 9 | First run under 60 s | **missing** | No onboarding or first-stamp page id. Location priming exists only as the `no-permission` state. |
| 10 | Widgets | **missing** | No widget mock in the prototype (native work). |
| 11 | Maps craft | **partial** | Clustering code in `roam-journey/zz-roam-opt.js` and a 列表 toggle. Monopoly labels are clipped at the edges, the status bar is unreadable, and there is no camera choreography in the shots. |
| 12 | Motion spec and interruptibility | **partial** | Long-press previews, swipe rows and the island morph in `zz-ix.js`. No card→page zoom observed; transitions are still CSS. |
| 13 | Apple Watch | **missing** | Native only; nothing mocked. |
| 14 | App Intents / Siri | **missing** | Native only; nothing mocked. |
| 15 | Wallet passes | **partial** | ticket-detail has 钱包, 调亮屏幕, 横屏出示 and the rotating QR (strong). There is no pass preview or "已入场" flip. |
| 16 | Real sensor kits | **partial** | Simulated in `gameplay/kits.js` (HTML can only demo them). |
| 17 | Focused IA | **missing** | The page count grew from 183 to 201. Duplicate ids remain (badges / p3-badge-wall, badge-3d / p3-badge-3d, friend-profile / user-profile per grep). There is no 主理人模式, and 成为商家 / 成为俱乐部主理人 rows remain in player settings. |
| 18 | Distinctive visual system | **partial** | The seal-red-on-paper language appears in collection-book and the seal moment. Everywhere else it is still generic white pills plus dark glass, and C11 applies. |
| 19 | Performance and resilience | **partial** | Offline, `netbar`, `结果待确认`-style states and skeletons exist. The bundle takes ~4.5 s to first paint in simulator Safari (tour lag), and the idle `netbar` peeks (C7). |
| 20 | Social impact story | **missing** | No "supported N independent shops" or heritage-credit strings anywhere (grep). |

---

## 4. Prioritised fix list

### P0: visible bugs (18)
1. **English salad (C1).** Stop substring replacement with keys under 3 characters in `proto.js` `tr()`. Add full-sentence keys for play-session, topic-detail, checkout, notifications, monopoly:place, me and play-hub. Add a render-all-states en lint.
2. **Dates and relative times (C2).** Format with `Intl`; affects club-detail, checkout, dc-events, home-feed, play-hub, play-recap, notifications, ticket-wallet, merchant-intro.
3. **Seal glyphs translated (C4).** collection-book (外→"Outer", 四→"Four") and channel "Holy". Mark them `translate="no"`.
4. **topic-detail en chapter title** "DOOR PLATE上'S YR PORTIONS": add an explicit key for "门牌上的年份".
5. **club-detail title wrap.** In `clubs-a/zz-club3.js:70`, move the `.cz-chan` 频道 button out of the title row (into the nav right or below the meta). Give the title `flex:1; min-width:0`, 2-line clamp and no orphan.
6. **Mini-player over content (C5).** Add a bottom inset to `.screen`, and hide the mini-player on pushed pages (home-feed, club-detail, post-detail…).
7. **`.netbar` peeking on every screen (C7).** Fix in `proto.css`.
8. **notifications push card.** The "打开" button wraps vertically; add `flex:0 0 auto; white-space:nowrap` to the `.np-card` button (`home-search/zz-discover.js:92`).
9. **channel-chat.** The pinned bar overlaps the first message; add a top inset equal to the pinned-bar height (`channel/chat.js:80`).
10. **play-session.** The 边走边听 sticky pill covers the story text; add bottom padding of ≥ 72 pt to the story, or dock the pill into a bottom bar (`gameplay/play-session.js:56`).
11. **roam-session.** The 城市点亮 ring caption overlaps the rail button; move the caption inside the ring or add 12 pt of rail spacing.
12. **me data mismatch.** Lv.1 / 0 days (`data.js:11`) vs Lv.6 / 5-day row (`member/zz-opt.js:61`); use one source of truth (`P.data.me`).
13. **me:empty renders normal data.** Implement the empty state (0 followers, a "开始第一次漫游" card).
14. **Ghost content under transparent navs (C6)** on clubs@600, post-feed@900, club-detail@700 and me@700, and hero text under the status bar on home@700.
15. **monopoly.** The status bar is invisible on the light map (add a top scrim). Map labels clip at the left and right edges; inset labels or flip their anchor near the edges.
16. **seal demo.** No scrim. "到站，盖印" overlaps the page heading, and the passport toast covers the mini-player's play button (`gameplay/zz-seal.js:51`, `P.seal`).
17. **Live Activity reset and hijack (C19).** Viewing a game page must not restart or replace the active run.
18. **city-fog:walking.** The hint card overlaps the place pill at the top.

### P1: polish (33)
1. Collapse to the HIG type scale. Remove all < 12 px text (167 declarations; start with `topic.js`, `roam-journey/_base.js`, the map and seal labels, and the "按住盖印" hint).
2. Bring every tappable chip, pin, text link and index letter to a 44 pt hit area (C14).
3. Remove content-layer glass (C12) from `.ro-card`, `.roam-pin`, `.channel-pinned`, `.tt5-mcard`, the roam-session stat tiles and `.home-city`.
4. Unify buttons (C11): one primary style per screen, themed accent. Replace the orange 继续 on play-hub, the green 出发 on city-fog and the white pills.
5. Use one radius set (C9) and a 4-pt spacing grid (C10) via tokens in `proto.css`.
6. Fix the segmented-tab underline inset on clubs, me and club-detail.
7. club-detail: style "退出" as a destructive action in the 更多 menu instead of a bare grey text link.
8. home: remove or fix the clipped "夹" glyph. In en, drop the duplicate uppercase English subtitles.
9. home-feed: hide the tab bar on this pushed page. Keep the title stable in the empty state (`推荐主题`).
10. clubs empty: change the copy to match the selected tab (推荐 → "还没有推荐的俱乐部").
11. post-feed: move the FAB clear of content (or use a tab-bar accessory). Hide the mini-player during `:loading`.
12. post-detail: rename 串文 → 帖文 (`channel/threads.js:352`). Enlarge 历史 / 举报 / 编辑 / 删除 into a ⋯ menu.
13. channel: un-clip the "活动中" status label at the avatar tab; add an inset for the mini-player.
14. publish-topic / publish-template: put the bottom CTA on a scroll-edge bar so the help text doesn't show around it.
15. play-session:error: use `ui.error()` with an icon and title; set a nav title.
16. city-picker: enlarge the index hit areas (whole-column drag); remove 完成; dedupe 杭州.
17. merchant-intro: replace the stock photo with house illustration; explain the disabled 继续 in `:step1`.
18. roam: tone down the white and green route card (dark card with a coloured edge).
19. fe-play: the 排队中 badge must not cover the chapter / 营业中 chips (stack them).
20. play-hub: add a scrim behind body copy on photo cards; fix "Chapter 3Clear".
21. ticket-detail en: re-template "QR code refreshes in 28 s"; stack the three action buttons as icon-over-label to avoid 2-line wraps.
22. order-list en: stop the action buttons wrapping (smaller copy: "Refund", "Details", "Pay"); use an ASCII colon.
23. checkout en: rename the title to "Checkout".
24. me en: rename the title "Home" → "Profile"; localise the weekdays (M T W T F S S).
25. city-fog en: give the road-name column 40% width or a stacked layout.
26. play-recap en: size the seal chips to fit the English or keep the 印 / 游 glyphs; use the same fixture stats in both languages.
27. Plurals (C3): "1 game", "1 recent group".
28. Brand 城瘾 vs 城印 (C16): owner decision, then a global replace.
29. Glossary (C17): 帖文 / 串文, 主页 / 首页, Club / Clubs, Event / Events.
30. Colour-only cues (C15): add shapes and text.
31. Reduce Motion: replace the global 0.01 ms rule (`proto.css:307`) with cross-fade alternatives.
32. `club-ai-plan`: add the page or remove it from the 项目工具 sheet (`clubs-a/detail.js:151`).
33. city-fog normal: open on the fog map with 1.7% as a glass HUD (ADA #2).

### P2: nice to have (20)
1. Add a first-run flow to a first stamp (ADA #9).
2. Add a 触感反馈 switch in settings and a haptic annotation overlay (#6).
3. Card→page zoom on topic cards (#12).
4. A Wallet pass preview and an "已入场" flip (#15).
5. Mock widgets on a home-screen page in the review panel (#10).
6. A 主理人模式 switch hiding merchant and owner tooling; merge duplicate ids (#17).
7. Social-impact lines in the monthly recap and merchant-intro (#20).
8. A seal-red accent token and paper grain on the passport and recap (#18).
9. Monopoly tilted camera and themed pins (#11).
10. An en pseudo-locale (+40%) pass on every page.
11. An en display font: pick a sans display face instead of the Times fallback on play-session titles.
12. Template tab icons: SF-style monochrome.
13. A 3D badge (p3-badge-3d).
14. Shorten bundle load (~4.5 s cold in simulator Safari): split pages per area.
15. dc-events: tighten the 活动邀请 card.
16. profile-edit: make 更换背景 a full-width row.
17. ticket-wallet: 44 pt chips.
18. search en: a shorter placeholder ("Search Chein").
19. Live Activity: make the lead distance tick down in the demo.
20. A `ui.empty` illustration set in the house style instead of the generic glyph circle.

---

### Top 15 defects (summary)
1. English word salad across 30+ pages from 144 single-character dictionary keys (C1).
2. Dates render as "12Month12Day" / "WeekSix" (C2).
3. Seal glyphs translated in collection-book ("Outer", "Four"); "Holy" server initial (C4).
4. topic-detail "DOOR PLATE上'S YR PORTIONS" is still unfixed from round 1.
5. The mini-player covers content on 8 screens, including pushed pages (C5).
6. club-detail title breaks into "外滩夜行俱乐 / 部" and a 4-line English title, caused by `.cz-chan`.
7. The hidden `.netbar` peeks at the top of every screen (C7).
8. notifications: the "打开" button wraps vertically.
9. channel-chat: the pinned 公告 covers the first message header.
10. play-session: the 边走边听 pill overlaps the story text.
11. me: Lv.1 / 0 days vs Lv.6 / 5 days; `me:empty` shows full data.
12. Ghost content and titles under transparent navs on clubs, post-feed, club-detail, me and home (C6).
13. monopoly: invisible status bar and edge-clipped labels; roam-session: ring caption over the button.
14. The seal moment has no scrim, overlaps the page and is a tiny 打卡 pill on arrival (ADA #1).
15. Type and target sprawl: 53 font sizes, 167 sub-12 px declarations, and many sub-44 pt chips, pins and links (C8, C14).
