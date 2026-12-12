# 城瘾 Chein: ADA / HIG audit, round 3

*2026-12-11. Target: `http://127.0.0.1:8766/test.html?phone` (bundle of `app/proto`). Device: simulator 618846E7 (iPhone 17, Safari). Criteria: `ADA-GAP.md`, `AUDIT-2.md`, owner rules 1–18 (`proto-review-1-feedback.md`).*

**Evidence:** `ada/audit3/` holds the contact sheets: zh in `zhA_1…4`, `zhB_1…4` and `zhC_1…3`; en in `enA_1…3` and `enB_1…4`; pop-ups, sheets, the seal and the island in `pops_1/2`; crops in `crop_ps.jpg`, `crop_home.jpg` and `crop_city.jpg`.

**Method:**
- 4 zh tours and 2 en tours, plus 10 single loads for pop-ups and demos.
- Each screen was shot at rest and, where relevant, scrolled.
- Static greps covered type sizes, radii, glass, reduce-motion and motion code. Headless Chrome is blocked, so there is no computed-layout scan.
- Bundle first paint is now about 3 s (about 4.5 s in round 2).

**Not re-reported (lead is working on them):**
- Mist opens on stats.
- The button→menu morph.
- Interruptible card zoom.

## Summary

**34 screens: 10 ADA-ready / 20 close / 4 needs work.** Round 2 was 4 / 18 / 12.

**Defects: 14 P0 and 24 P1.** Of the 18 round-2 P0s:
- 12 are fixed;
- 3 are partly fixed (the mini-player over content, ghost content under the nav, the Live Activity reset);
- 3 are still open (the play-session pill, the city-fog / monopoly status bar, and the roam-session caption, which now overlaps the chips instead).

**Verdict.** The prototype is no longer blocked by English or by layout breakage. Most of it now looks like a coherent, high-quality dark iOS 26 app:
- Revolut pop-ups.
- The Threads feed and the Discord channel.
- The seal moment with a scrim.
- The recap.
- The collection book.
- Clean settings, orders and search.

It is **not yet ADA-level** as a design prototype. Four things block it:
1. **The signature play moments are the weakest screens.**
   - play-session: the 边走边听 pill sits over the story, the story text shows through the nav title, and the en story is still half Chinese.
   - roam-session:arrived: the arrival text is squeezed to one character per line, and en "Check in" is clipped.
   - Mist (in progress).

   ADA juries judge the core loop first.
2. **The embedded games clash with the shell.**
   - Mist draws its own fake "21:40 5G" status bar under the shell's 9:41.
   - Monopoly's toast covers the status bar.
   - `monopoly:place` and `city-fog:walking` ignore their state.
3. **Motion is still canned.** WAAPI keyframes with fixed durations; no interactive edge-swipe back; no velocity hand-off. The jury tests whether motion can be interrupted.
4. **ADA-GAP items with nothing in the HTML:**
   - first run to first stamp (#9);
   - focused IA (#17: merchant and club-owner rows still in player settings);
   - social impact (#20);
   - widgets (#10).

## 1. Per-screen table

Both languages are checked unless a row says otherwise.

| Screen | Verdict | Defects (location) |
|---|---|---|
| home | close | 1. **The 我的票夹 / "My tickets" heading is still half-hidden under the mini-player** (y≈600; `crop_home.jpg`). The hero is about 40 pt too tall for the first viewport.<br>2. **The decorative "夹" glyph is still clipped at x=0** behind CHEIN, in zh and en.<br>3. en @700: the "Featured themes" heading is fully hidden under the top band, while zh shows it.<br>Fixed: en duplicate subtitles; scroll-edge band. |
| home-feed (push) | close | 1. **As a pushed page it still shows the full dock with 首页 selected.** Owner rule 17 says the feed is part of home: remove the push entry, or hide the dock.<br>2. The "主题 THEMES" label mixes languages.<br>3. en "Official event" should be plural. |
| roam | close | 1. **The avatar is still above the large title 漫游 at top-left.** This violates owner rule 8, which wants it top-right.<br>2. The NO.01 route card is still an opaque white and green slab on the dark map.<br>3. Map pins are under 44 pt. |
| play-hub | close | 1. **The orange filled 继续 / Continue on the 城市定向 card** breaks the "primary = white" rule (owner 18). The page has three button styles.<br>2. The grey body copy over the postbox photo still needs a scrim. |
| fe-play | **ADA-ready** | The 排队中 badge now stacks under 营业中. Nit: the badge is orange on a photo. |
| play-session | **needs work** | 1. **The 边走边听 pill still overlaps the story text** (zh_16/19, en_04/07; `pages/gameplay/play-session.js:56`).<br>2. **Story text shows through the scrolled nav title**, "…永嘉路邻里…" behind "一猫三主 · 永嘉路红砖街角" (`crop_ps.jpg`). This breaks "titles never obstructed".<br>3. **en: the story body is still Chinese with English words injected**: "你在 Yongjia Road 和 Shaanxi South Road 的路口", "Owner 出差前…", "邻居的 Name", "Middle 一张是水彩", "Thu下午", "Passed", "Found".<br>4. The en title falls back to a Times-like serif.<br>Fixed: `:error` now has an icon, a title and a nav title. |
| monopoly (embedded) | close | 1. **On entry, the "有人来你的店打卡了" toast covers the status bar and island.**<br>2. "餐厅" pins are clipped at x=0.<br>3. The game is reused as-is (owner 16): only the shell-side entry can be fixed. |
| monopoly:place | close | The state is ignored and renders the same as normal. Remove it from the review states, or pass a deep-link into the game. |
| city-fog (embedded) | **needs work** | 1. Opens on stats (known, in progress).<br>2. **The game's own fake status bar ("21:40 · 5G") renders inside the phone under the shell's 9:41 and island.** Two clocks.<br>3. `:walking` is ignored.<br>4. The green 出发 is a fourth button style. |
| roam-session | **needs work** | 1. **The arrival card squeezes 到达河畔咖啡 into a one-character column** (到达 / 河畔 / 咖啡 / 城市 / 据点…). The 打卡 + 按住盖印 button takes the width (`roam-journey/roam.js:108`; the text div has `flex:1` but no `min-width:0` and no wrap).<br>2. **en: the button is clipped to "eck in ◯ Hold to sta".**<br>3. The 14.7% ring now overlaps the 外滩夜行 chip and the List chip. en "Light up a district" wraps in its tile.<br>4. White 9:41 on the light fog map has low contrast.<br>5. **Opening the page restarts the island timer at 0:00**, and the timer stays replaced on later pages (C19). |
| play-recap | close | 1. **The stats differ by language for one fixture:** zh 1.3 km / 44 min / 3 / 7.7%, en 1.7 / 58 / 4 / 10.0.<br>2. @600: an empty dark band above the 保存图片 / 分享 row.<br>3. en "Hide start and end · 150 m before and after hidden" is clumsy; use "Hide first and last 150 m". |
| clubs | close | 1. **The segmented underline still starts at x=0** (推荐 / Recommended).<br>2. When the dock collapses, a stray dark capsule shows between 首页 and 漫游 (zhA f22).<br>Fixed: mini-player removed; empty copy matches the tab. |
| club-detail | **ADA-ready** | The title fits on one line (zh) or two (en); 退出 is gone; the error state is good. Nit: "进入频道" is a blue text link. |
| post-feed | **ADA-ready** | Threads parity; the dock hides and ＋ takes its place; the loading state has no mini-player. |
| post-detail | close | 1. **The ＋ FAB sits directly above the reply composer**, so there are two bottom controls and comments run under them. Threads has no FAB on detail; drop it here.<br>Fixed: the 串文 → 帖文 rename. |
| channel | close | 1. **The green "活动中" / "Speaking" label is still clipped under the avatar dock button** (bottom-right).<br>Fixed: "Holy" and the mini-player. |
| channel-chat | **ADA-ready** | The pinned-bar overlap is gone; en is clean. |
| dc-events | close | 1. The 12 / 19 / 26 date chips are about 24 pt.<br>2. en: `invited you to " Bund Night Walk` has a stray space and a straight quote. |
| template | close | 1. The 3D-emoji 主题 / 玩法 tab icons clash with the monochrome icons.<br>2. "全部主题" rows run under the dock, which is acceptable. |
| topic-detail | close | 1. en: "Chein Official Publish" should read "Published by Chein Official".<br>2. The stats row clips a 4th column at the right edge ("To…"), and "Earned on clear" is cut at the bottom.<br>Fixed: "DOOR PLATE上'S YR"; the tag/dots collision. |
| publish-topic | close | 1. The 去补全 chip is small and orange.<br>2. The step tabs are ≈11 px.<br>The CTA bar now has a scroll-edge fade. |
| publish-template | close (zh) / **needs work (en)** | 1. **en nav title "Publish a game templat" is truncated with no ellipsis and touches the 👁 button.** Use "Publish game" or a large title.<br>2. The radio circles are about 22 pt. |
| me | close | 1. **On `:empty`, the dock shows a lit selection well on 俱乐部 / Clubs** (zh and en, reproducible), though no tab is current.<br>2. The page title 主页 is easily confused with 首页 (en "Profile" is fine).<br>Fixed: the Lv / streak data; `:empty`; the sticky tabs. |
| settings | close | 1. **成为俱乐部主理人 / 成为商家 ("Become a club host" / "Partner with Chein") are still in player settings** (ADA #17). |
| profile-edit | **ADA-ready** | 更换背景 is now a full-width row. |
| ticket-wallet | close | 1. The title "票夹 / Tickets" is a 22 pt inline title, not the large title other pushed pages use.<br>2. The team chip is about 30 pt. |
| ticket-detail | close | 1. **zh: the action tiles wrap with a one-character orphan:** "调亮屏 / 幕", "横屏出 / 示".<br>2. en: "Bund Origin" for 外滩源 should be "Rockbund".<br>Fixed: the QR countdown copy. |
| checkout | **ADA-ready** | The "Checkout" title is fixed. Nit: the red asterisk is a colour-only cue. |
| order-list | **ADA-ready** | en: "Refund / Details / Pay" no longer wrap. Nit: the address reads "22 East Zhongshan No. 2 Road". |
| notifications | **ADA-ready** | The 打开 wrap is fixed. |
| search | **ADA-ready** | Nit: en "City exploration" wraps in its tile. |
| city-picker | **needs work** | 1. **The A–Z index column overlaps "重新定位" / "Locate me" and the current-location row** (`crop_city.jpg`).<br>2. The letters are about 9 px and blue, with ~14 pt targets.<br>Fixed: 完成 removed; 杭州 deduped. |
| merchant-intro | close | 1. **en `:step1`: "标 * are required"** (the 标 leaked) and the placeholder **"11 people Phone number"** (`home-search/merchant.js:157` and the 11位 placeholder).<br>2. en "Shop name" wraps.<br>Fixed: the stock photo replaced with an illustration; the disabled hint added. Brand 城瘾 is now correct per owner rule 15. |
| collection-book | **ADA-ready** | The seal glyphs are no longer translated in en. Nit: the labels are 11 px. |

**Pop-ups, sheets, island and seal:**

| Item | Verdict | Defects |
|---|---|---|
| `pop=asheet` | ADA-ready | Revolut card, grey pills, red 举报. |
| `pop=dialog` | ADA-ready | Icon, title and grey text; red-on-white destructive pill and grey 再想想. |
| `pop=done` | ADA-ready | — |
| `sheet=myqr` | close | It has a ✓ confirm button while it only displays a code. Keep ✕ only. |
| seal demo | ADA-ready | A dark scrim and centred paper stamp; no overlap now. |
| `di=route / message / invite / team` | close | **The primary actions (打开 / 来 / 接受 / 加入) are blue filled.** Owner rule 18 says primary buttons are white everywhere. The expanded island covers the page top with no dim, which is acceptable. |
| play-session:error, club-detail:error | ADA-ready | — |

## 2. ADA-GAP top-20

| # | Item | Status | Note |
|---|---|---|---|
| 1 | 落印 seal | partial | The demo is now right (scrim, centred). The in-game trigger on roam-session:arrived is broken (squeezed card, en clipped). |
| 2 | Real fog | partial | Known: it opens on stats. There is also the double status bar. |
| 3 | Live Activity / island | partial | Rich demos. Blue primaries; roam-session still restarts and replaces the run timer. |
| 4 | Accessibility | partial | Sub-12 px declarations fell from 167 to 6. Reduce Motion now uses a 0.2 s opacity cross-fade (`proto.css:620`). Gaps: sub-44 targets (city index, date chips, radios, pins) and colour-only asterisks. |
| 5 | One floating glass layer | partial → near | The mini-player shows only on home and roam. It still clips 我的票夹 on home. 87 `backdrop-filter`s in pages (down from 152), so some content glass remains. |
| 6 | Haptics | partial | Only a combined 声音与震动 toggle. There is no haptic annotation, and the owner's no-sound rule suggests renaming it to 触感反馈. |
| 7 | Recap | done | The zh/en data mismatch remains. |
| 8 | Localisation | partial (was missing) | Salad is largely gone. Remaining: the play-session story, merchant `:step1`, "Publish", "templat", 外滩源. |
| 9 | First run | missing | — |
| 10 | Widgets | missing | — |
| 11 | Maps craft | partial | Monopoly edge labels; roam pins; status-bar contrast on light maps. |
| 12 | Motion / interruptibility | partial | The card zoom exists (`proto.js:297`, WAAPI with a fixed 400–520 ms cubic-bezier). There is no edge-swipe back and no velocity or retarget; the morph and zoom are in progress. |
| 13 | Watch | missing | Native. |
| 14 | App Intents | missing | Native. |
| 15 | Wallet | partial | There is no pass preview and no "已入场" flip. |
| 16 | Sensor kits | partial | Simulated. |
| 17 | Focused IA | missing | Merchant and club-owner rows remain in settings; duplicate ids not merged. |
| 18 | Distinctive visual system | partial | Seal red is used on collection-book, recap and seal. Elsewhere it is white plus glass, and play-hub orange and fog green remain. |
| 19 | Performance | partial → near | About 3 s first paint; the netbar is fixed (`proto.css:613`). |
| 20 | Social impact | missing | — |

**Total:** 1 done, 13 partial, 6 missing (round 2: 1 / 12 / 7).

## 3. Prioritised fixes

### P0: visible bugs
1. **play-session pill.** In `pages/gameplay/play-session.js:56`, replace the sticky 边走边听 pill with a docked bottom bar: an opaque glass band, 52 pt, full width, `env(safe-area)`. Give the story `padding-bottom` of at least 96 px.
2. **play-session nav.** Make the scrolled nav band solid glass, the same as the shared `.screen.scrolled>.nav::before`. Text must not show behind the title.
3. **play-session en story.** Add full-paragraph en keys for the chapter story (the `zz-en.js` override). Never let substring keys run inside story paragraphs; mark the story container `data-notr` until it is translated. Also set the en display face to the system sans, not serif.
4. **roam-session arrival card** (`roam-journey/roam.js:108`, `_base.js:230` `.§arrive`):
   - Add `flex-wrap:wrap` and give the text div `min-width:0; flex:1 1 160px`.
   - Move 稍后 / 打卡 to a second row: 打卡 full width (52 pt, white, with the hold ring inside); 稍后 as a grey pill.
   - This also fixes the en "eck in" clip.
5. **roam-session ring.** Move the 14.7% ring below the chip rows, or reserve a right gutter of 64 px on the chip row.
6. **Live Activity.** Only explicit 开始 / 继续 may replace `P.play.active` and restart the timer. Guard the roam-session render or bind path from starting a run on view.
7. **city-fog double status bar.** When embedded through `pages/core/zz-games.js`, hide the game's own status bar with a CSS override injected into the iframe, or crop the frame to start below the status bar. Do the same check for Monopoly's toast: delay it by about 1.5 s, or offset it below the island.
8. **city-picker.** Shrink the current-location row to `padding-right:28px` so it clears the index. Give the index a 28 pt-wide hit column with whole-column drag. Use 11 px grey letters, not blue.
9. **publish-template en title.** Use the short key "Publish game", or `text-overflow:ellipsis` with `max-width: calc(100% - 2×56px)` on the nav title.
10. **merchant-intro en `:step1`.** Add keys for "标 * 的是必填" → "* Required" and "11位手机号" → "11-digit mobile number" (`home-search/merchant.js:157`, `home-search/feed.js:177`).
11. **home.** Reduce the hero so 我的票夹 clears the mini-player: `.home-c` should be `min-height: calc(100% - 150px)`, or drop the `height:48px` spacer in `pages/core/roots.js` home render. Remove or reposition the clipped "夹" artwork in `assets/home-bg.jpg` (shift `background-position` or crop).
12. **ticket-detail zh tiles.** Make the tiles 72 pt wide, or use 2-character labels (调亮 / 横屏 / 钱包) with `white-space:nowrap`.
13. **Island banners.** Make the primary action a white pill with black text (`pages/core/zz-ix.js` banner button class), per owner rule 18.
14. **me `:empty` dock.** Clear the selected-tab well when the current root is `me` (the `switchTab` state path in `proto.js`). Also check the stray capsule seen on clubs during dock collapse.

### P1: polish
1. roam: move the avatar to the top-right glass group (owner rule 8). Make the route card a dark elevated card with a coloured leading edge. Give pins a 44 pt hit area (`::after{inset:-8px}`).
2. play-hub: make 继续 a white pill, so there is one primary style. Add a 35% bottom scrim behind card body copy.
3. home-feed: drop the standalone push, or hide the dock on it. Replace "主题 THEMES" with 主题 / "Themes".
4. clubs (and the club-detail / me tab component): inset the segmented underline to the label width (`clubs-a/00-shared.js:77` thumb maths).
5. post-detail: hide the ＋ FAB when the reply composer is present.
6. channel: lift or inset the "活动中" voice-status label above the dock (an `.screen` bottom inset of 110 px on the channel list).
7. topic-detail: en "Published by Chein Official". Make the stats row 3 columns, or scroll it with a fade. Un-clip "Earned on clear".
8. play-recap: one fixture for both languages. Remove the empty band at @600. Shorter en privacy copy.
9. dc-events: 44 pt date chips; fix the en quote spacing.
10. ticket-wallet: use the large-title pattern like the other pushed pages; 44 pt team chip.
11. ticket-detail en: 外滩源 → "Rockbund".
12. settings: move 成为俱乐部主理人 / 成为商家 behind a 主理人模式 entry (ADA #17).
13. Rename 声音与震动 to 触感反馈 / "Haptics", since the owner banned UI sound.
14. template: monochrome SF-style 主题 / 玩法 icons.
15. publish-topic and publish-template: radios and 去补全 at a 44 pt hit area; step labels at least 12 px.
16. sheet `myqr`: remove the ✓; keep ✕ plus 保存图片.
17. monopoly:place and city-fog:walking: remove the dead review states, or deep-link the state into the embedded game.
18. Motion: add an interactive left-edge swipe-back that tracks the finger, with a velocity-based spring to finish or cancel, and retargetable card zoom (in progress).
19. Use one radius token set: 40 distinct `border-radius` values remain.
20. Collapse to the type scale: about 50 distinct font sizes remain (12.5 / 13.5 / 14.5 / 15.5…).
21. Content-layer glass: 87 `backdrop-filter`s in pages. Audit `.ro-card`, the roam-session stat tiles and `.home-city`.
22. Colour-only required asterisks (checkout, merchant): add "必填" / "Required".
23. ADA #9: a first-run flow ending in a first stamp. ADA #20: a social-impact line in the recap and merchant-intro ("你这个月支持了 4 家独立小店").
24. en search: the "City exploration" tile wraps; shorten it to "Explore".
