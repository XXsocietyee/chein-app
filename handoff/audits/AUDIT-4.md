# 城瘾 Chein: ADA / HIG audit, round 4

*2026-12-11. Target: `http://127.0.0.1:8766/test.html?phone` (bundle of `app/proto`, HEAD `1add29d5b` proto v21). Device: simulator 618846E7 (iPhone 17, Safari). Criteria: `ADA-GAP.md`, `AUDIT-3.md`, owner rules 1–18 (`proto-review-1-feedback.md`). Not flagged by owner decision: primary buttons white; 漫游 avatar top-left; 成为商家 / 成为主理人 rows in settings.*

**Evidence:** `ada/audit4/`:
- zh contact sheets `zh_1…7.jpg`; en `en_1…3.jpg`;
- new pages `new_onb1.jpg`, `new_2.jpg`, `new_3.jpg`;
- island and pop-ups `pops.jpg`;
- crops `crop_home.jpg`, `crop_onbloc.jpg`, `crop_en.jpg`;
- raw frames `raw_*.png`. Re-run any frame with `audit4/shot.sh <name> "&tour=<id>"`, and montage with `mont.py`.

**Method:**
- 50 zh single-page loads, 30 en loads, 4 pop-up and island loads, plus `?onboard`.
- Static greps for type, radii, glass, reduce-motion and haptics.
- Code read of `proto.js` push / pop / `edgeSwipe` and `zz-ix.js` menu morph. A real left-edge swipe in Safari triggers Safari's own back gesture, so swipe-back was judged from code.

**Viewport caveat.** In `?phone` mode Safari gives the phone about 730 pt of height, not 874 pt. Anything described as "under the CTA / mini-player at rest" would clear on a real iPhone 17, but not on a 667 pt SE. The same setup was used in round 3, so the comparison holds.

## Summary

**Round-3 set of 34 screens: 28 ADA-ready / 6 close / 0 needs work** (round 3: 10 / 20 / 4).
- `monopoly:place` and `city-fog:walking` were removed as states, which resolves them.
- **With the 9 new pages: 43 screens, 33 ready / 10 close / 0 needs work.**

**All 14 round-3 P0s are verified fixed in zh:**
1. The play-session pill and nav.
2. The en story.
3. The arrival card layout.
4. The ring position.
5. The double status bar.
6. The Monopoly toast.
7. The city-picker index.
8. The publish-template title.
9. Merchant en.
10. The home "夹" art.
11. The ticket tiles.
12. White island buttons.
13. The `me:empty` dock well.

**Also confirmed fixed:**
- the clubs underline;
- the post-detail ＋;
- the recap data parity;
- the template icons;
- 触感反馈;
- the 必填 text;
- 我的 as the title.

**What is left:**
- One en regression on the signature moment: "Check / in" wraps inside the hold button.
- A handful of en dictionary leftovers.
- Data-coherence issues.
- Motion physics that is good but not yet spring/velocity-continuous.

**Verdict.** The prototype is now at ADA *finalist* level as a design prototype, and close to winner level on Interaction:
- **The core loop.** First run → stamp where you stand → passport → roam → arrival seal → recap is now complete, coherent and beautifully paced.
- **First run.** It is the strongest addition. It gives honest location priming with reduced-accuracy and denied branches, a hold-to-stamp that VoiceOver can trigger, and deferred sign-in that resumes the action. It is Moonlitt-grade.
- **Social impact and widgets.** These give credible ADA #20 and #10 stories.

It is not yet unambiguously award-level, for four reasons:
1. **The city still isn't the hero inside the game.** Mist opens on a stats sheet over a faint map. The owner has locked that game as-is, so this needs an owner decision. Impact-memory and privacy-nearby draw dots on a void, not streets.
2. **The visual system is not yet one voice.**
   - Seal red, orange numerals, the green 出发 and a New York serif appear only on impact and safety.
   - There are 44 radii and 51 font sizes.
   - Glass in pages grew from 87 to 110 `backdrop-filter`s.
3. **Motion.** It is interruptible in the important places but settles on fixed béziers. A re-grab during the settle jumps. A zoom-pushed page swipes back as a slide, not a shrink into its card.
4. **en has a few visible slips on high-traffic screens.**

What only the native app can prove:
- real Live Activities and widgets;
- haptics (`navigator.vibrate` is a no-op on iOS, so today no reviewer can feel one);
- Dynamic Type and VoiceOver rotors on the maps;
- 120 Hz glass and fog performance (glass was 14 fps in Safari);
- MapKit fog;
- Watch and App Intents.

ADA #3, #4, #6, #10, #13, #14 and #19 are judged there. The HTML can only promise them.

## 1. Per-screen table

Both languages are checked unless a row says otherwise. *Fixed* lists round-3 items verified this round.

| Screen | Verdict | Remaining defects / notes |
|---|---|---|
| home | close | **The "MY TICKETS" subtitle is still clipped by the mini-player at rest** (`crop_home.jpg`; the heading itself clears). It would clear at 874 pt. Fix it for small phones by reserving the mini-player height: the scroll content needs `padding-bottom` ≥ 150 px, or tuck section subtitles above the fold. *Fixed:* clean hero background ("夹" gone). |
| home-feed | ready | It is embedded in home (`roots.js:45`); the standalone page hides the dock. The 主题 THEMES bilingual label matches the hero motif, which is acceptable. |
| roam | ready | *Fixed:* the route card is now dark with a coloured edge. |
| play-hub | ready | *Fixed:* 继续 / Continue is white; the scrim is behind the copy. |
| fe-play | ready | — |
| play-session | close | 1. **en: the chapter meta line still renders in a Times serif and reads "To walk this chapter 2 stops · about 18 min"** (`crop_en.jpg`). `.gameplay-sub` is missing from the en sans override (`proto.css` ~line 709), and `play-session.js:55` "本章要走 N 站 · 约 M 分钟" needs a key: "N stops · about M min".<br>2. The floating 边走边听 / "Listen as you walk" pill sits over the last lines of the story with no scroll-edge band (zh@900, en@900).<br>*Fixed:* the solid nav band; the full English story. |
| monopoly | ready | *Fixed:* the toast and the status bar. The edge pins clipped at x=0 are inside the game (owner rule 16). |
| monopoly:place | resolved | The dead state was removed. |
| city-fog | close | 1. **It still opens on the 1.7% stats sheet, not the fog map.** This is the game as the owner shipped it (rule 16), so it needs an owner decision (ADA #2).<br>2. The green 出发 is a fourth button style.<br>3. The shell's back button sits at the bottom-left, touching the game's 图鉴 tile.<br>*Fixed:* the double status bar; the dead `:walking` state. |
| roam-session | close | 1. **en: the arrival button wraps "Check / in ◯ Hold to / stamp"** (`crop_en.jpg`). The seal module appends the hold label (`gameplay/zz-seal.js:112`) into a 50/50 split with 稍后.<br>2. **en "Arrive Bund Origin"** should read "Arrived at Rockbund".<br>3. `:arrived` shows 时长 00:00 with 1.18 km walked.<br>4. The island shows the 外滩夜行 chapter run (42:02) while the page times a roam (03:36). Two concurrent runs read as a bug.<br>*Fixed:* the arrival layout in zh; the ring position. |
| play-recap | ready | *Fixed:* zh and en now match (2.2 km / 74 min / 5 / 12.9%); the band at @600. Nit: the 漫游记录 / 再玩一局 bar floats on the seal card with no fade. |
| clubs | ready | *Fixed:* the underline is inset to the label. |
| club-detail | ready | — |
| post-feed | ready | — |
| post-detail | ready | *Fixed:* the ＋ is gone on the thread. |
| channel | ready | — |
| channel-chat | ready | — |
| dc-events | ready | Nit: the date chips are about 36 pt visually. Confirm a 44 pt hit area. |
| template | ready | *Fixed:* monochrome tab icons. |
| topic-detail | ready | *Fixed:* the 3×2 stat grid. |
| publish-topic | ready | *Fixed:* 必填 is text, not colour only. |
| publish-template | ready | *Fixed:* en "Publish game". |
| me | ready | *Fixed:* the title is 我的; no lit dock well on `:empty`. |
| settings | ready | *Fixed:* 触感反馈. The owner keeps the merchant and host rows. |
| profile-edit | ready | — |
| ticket-wallet | ready | *Fixed:* large title. |
| ticket-detail | close | **en: "Show in landscape" overflows its tile** ("how in landscape"; `crop_en.jpg`). Use "Landscape", or let the tiles grow. *Fixed:* zh labels. |
| checkout | close | **en: "Meeting point · Bund Origin"**, because the global key `"外滩源": "Bund Origin"` was never overridden. Phrases already say Rockbund. Also seen on roam-session. |
| order-list | ready | — |
| notifications | ready | — |
| search | ready | — |
| city-picker | ready | *Fixed:* the index clears the location row; grey letters. |
| merchant-intro | ready | The en step-1 state was not re-checked. |
| collection-book | ready | — |
| **onb-hero** (new) | ready | The city under fog with one 开始; "不用注册，30 秒盖下第一枚印". This is the strongest first screen in the app. |
| **onb-location** (+5 states) (new) | close | 1. **The honesty copy ("始终 · 可选 … 不开，一样能玩") and the 4th row in `loc-reduced` / `loc-denied` sit under the sticky CTA at rest** (`crop_onbloc.jpg`). Shrink `.onb-prev` from 200 to 150 px, or drop the sub to 14 px, so the whole argument fits above the CTA on a 667 pt phone.<br>2. The mock system alert draws a blue focus ring on 允许一次, which iOS doesn't. Use a plain glass pill.<br>Otherwise excellent: When-In-Use vs Always explained, a live preview of the fog lifting, and reduced and denied branches. |
| **onb-stamp** (+3) (new) | ready | Hold for 0.9 s with a ring. VoiceOver and keyboard can stamp directly (`onboarding.js:338`). Reduce Motion falls back to opacity. The passport lands with 1 stamp. |
| **onb-account** (new) | close | 1. The `normal` state is a review launcher (three grey buttons under the title 延迟登录), not a player screen. Label it as a demo, or open straight on the sheet.<br>2. **The sheet says "这台手机上有 12 枚印章"** while first-run players have 1. Bind it to the real count.<br>The sheet itself is ready: Apple first and Revolut style. |
| **impact-month** (+first-month, empty) (new) | ready | It has a strong Gentler-Streak tone and a 独立小店 definition footnote. Note: it introduces an editorial New York serif (`--imp-serif`) used nowhere else (see P1). |
| **impact-memory** (new) | close | The "老城记忆" map is yellow dots on a black void. Put them on the real dark city tiles used by roam, so the city is the hero (ADA #2 and #11). |
| **safety-share** (+sharing, no-contacts) (new) | ready | The blue status-bar clock while sharing is a lovely native touch. Nit: en "A-You" for 阿柚; use "Ayou". |
| **privacy-nearby** (new) | close | The "real vs fuzzed" preview tiles are blank dark squares. Show the same street tile with a 200 m blurred disc. The copy is good. |
| **widgets-gallery** (+sky / appearance / annotated) (new) | ready | It shows every family, plus Lock Screen, StandBy and Control Center, at real geometry, with sky tints. Nits: the annotated overlay leaks Chinese in en ("Light up a district 后即时") and "AppIntentConfiguration" overflows its box. |

**Pop-ups, sheets and island:** `pop=asheet` is ready. `di=route` and `di=invite` are ready (*fixed:* white primaries). `?onboard` starts first run correctly, and the island is a plain pill during onboarding (`onboarding.js:49`).

## 2. ADA-GAP top-20

| # | Item | R3 | R4 | Note |
|---|---|---|---|---|
| 1 | 落印 seal | partial | **near** | It now appears in three places: the demo, the first-run hold-to-stamp and the roam arrival. Blocker: the en arrival button wraps. |
| 2 | Real fog / city as hero | partial | partial | Onboarding sells the fog beautifully. But Mist opens on stats (owner-locked), and the impact-memory and privacy maps are a void. |
| 3 | Live Activity / island | partial | partial | HTML demos are complete with white primaries. Still: the roam-session page timer and the island run disagree. Native only from here on. |
| 4 | Accessibility | partial | near | The hold has a VoiceOver path; onboarding aria is thorough; 必填 is text; 4 sub-12 px declarations remain. Gap: the panel's Reduce Motion toggle doesn't reach the WAAPI zoom and swipe (`proto.js:301` reads only `matchMedia`). |
| 5 | One glass layer | near | near | The mini-player is only on home and roam. But page glass rose from 87 to 110 `backdrop-filter`s (+23 in the new pages). |
| 6 | Haptics | partial | partial | Renamed to 触感反馈. There is no vocabulary: about 10 ad-hoc `navigator.vibrate` calls (no-op on iOS) and no reviewer-visible haptic cue. |
| 7 | Recap | done | done | Data parity fixed. |
| 8 | Localisation | partial | near | The story is fully English. Leftovers: Bund Origin ×2, Check-in wrap, Show in landscape, chapter meta, A-You, annotation leak. |
| 9 | First run | missing | **done (HTML)** | The hero → priming (5 states) → stamp (3) → passport → deferred sign-in loop works via `?onboard`. `requireAccount` is wired into post and pay. |
| 10 | Widgets | missing | **done (design)** | Every family plus sky tints plus native annotations. Shipping it is native only. |
| 11 | Maps craft | partial | partial | The roam card is fixed. New void maps; the monopoly edge labels remain. |
| 12 | Motion / interruptibility | partial | **near** | 1:1 edge swipe with velocity finish or cancel. The zoom reverses mid-open. The button→menu FLIP morph is reversible. See P1 for the remaining physics. |
| 13 | Watch | missing | missing | Native. |
| 14 | App Intents | missing | missing | Native. The widget annotations specify the intents. |
| 15 | Wallet | partial | partial | Unchanged: no pass preview, no "已入场" flip. |
| 16 | Sensor kits | partial | partial | Simulated. |
| 17 | Focused IA | missing | partial | The owner keeps the settings rows. Duplicate ids are still registered: `badges` / `p3-badge-wall`, `badge-3d` / `p3-badge-3d`, `friend-profile` / `user-profile`. |
| 18 | Distinctive visual system | partial | partial | Seal red and paper now carry first run and the passport. But there is orange in impact numerals, a green 出发, a one-page serif, 44 radii and 51 font sizes. |
| 19 | Performance | near | near | Unchanged. Real fps is native only. |
| 20 | Social impact | missing | **done (HTML)** | Monthly impact, heritage memory, live-route safety, fuzzed nearby. Gap: it is only reachable from 我的; there is no line in play-recap or merchant-intro. |

**Total: 4 done, 14 partial or near, 2 missing** (round 3: 1 / 13 / 6).

## 3. Prioritised remaining fixes

### P0: visible on the signature path
1. **roam-session arrival button, en.**
   - In `roam-journey/_base.js:231`, set `.§arracts .rv-btn[data-rjact=checkin]{flex:2}` and give the inner labels `white-space:nowrap`.
   - In en, show only "Hold to stamp" with the ring. Drop the duplicated "Check in" that `gameplay/zz-seal.js:112` appends, or use the label "Stamp".
2. **外滩源 → Rockbund globally.** Add `"外滩源": "Rockbund"` to `i18n/delta_en_zz_override.json` and rerun `merge.py`. This fixes roam-session and checkout. Also change en "Arrive X" to "Arrived at X" (`roam.js:108` key `到达 ${name}`).
3. **play-session en chapter meta.**
   - Add `.gameplay-sub,.gameplay-k` to the en sans override (`proto.css`, the `html[lang="en"] .gameplay-p…` rule).
   - Key `本章要走 {n} 站 · 约 {m} 分钟` → "{n} stops · about {m} min" (`play-session.js:55`).
4. **ticket-detail en tile.** "横屏出示" → "Landscape", or make the tiles `min-width:96px` with `white-space:nowrap` on the label.

### P1: polish and coherence
1. **One run, one island.**
   - On roam-session, the Live Activity should show the roam (03:36, next stop 河畔咖啡), not the 外滩夜行 chapter run.
   - Or show a "两个进行中" stack.
   - Also fix `:arrived` 时长 00:00 vs 1.18 km.
2. **One city-% fixture.** It is 17.4 in widgets, 14.2 on the roam-session ring, 12.9 in recap and 1.7 in fog. Pick one per city in `data.js` and read it everywhere. Juries notice a story that doesn't add up.
3. **onb-location fits above the CTA on a 667 pt phone.** Use `.onb-prev{height:150px}` and tighten the row gaps. Remove the blue focus ring from the mock alert's 允许一次.
4. **onb-account.** Bind "12 枚印章" to the real stamp count. Make `normal` open straight on the sheet, or caption it as a review launcher.
5. **impact-memory and privacy-nearby maps.** Reuse the roam dark tile background (`.onb-mapimg` / roam map) under the dots and the fuzz disc.
6. **Motion physics** (`proto.js:377–416`, `push` / `pop`):
   - finish the edge swipe with a spring that inherits the release velocity, not a fixed `cubic-bezier(.2,.9,.3,1)`;
   - on pointerdown during a settle, read the current computed `translateX` and continue from it, so there is no jump;
   - when the top page has `entry.origin`, make the swipe-back scale and clip toward the card, as iOS 18's zoom does, rather than slide;
   - make `reduce()` also check `phone.classList.contains('reduce-motion')`, so the panel toggle covers the WAAPI zoom.
7. **city-fog.** Ask the owner for a `?view=map` deep-link into Mist, so it opens on fog with the 1.7% as a HUD. Move the shell back button to the top-left glass position used everywhere else (`zz-games.js` `.gm-back`).
8. **Haptic vocabulary.** Add `P.haptic(name)` (selection / light / success / warning / seal) in `proto.js`. In the review panel, flash a small "◉ .success" chip, so reviewers can see cause and effect. Route the ~10 `navigator.vibrate` calls through it (ADA #6).
9. **Social impact in the loop.** Add the line "这次路过 2 家独立小店 ›" in play-recap (→ impact-month) and in merchant-intro ("城瘾玩家本月光顾独立小店 1,240 次").
10. **Visual system.**
    - Decide whether New York serif is Chein's "voice" face. If yes, use it on recap, story and impact; if no, drop `--imp-serif`.
    - Impact numerals: seal red or white, not orange.
    - Consolidate to the token scales: 44 radii and 51 font sizes now.
    - Audit the 23 new `backdrop-filter`s in onboarding, impact and widgets: content cards should be solid elevated surfaces.
11. **IA.** Unregister or alias the duplicate ids (`badges` / `p3-badge-wall`, `badge-3d` / `p3-badge-3d`, `friend-profile` / `user-profile`).
12. **Small items.**
    - home: reserve the mini-player height at the end of the scroll.
    - play-session: add a scroll-edge band behind the "Listen" pill.
    - play-recap: add a scroll-edge band behind the CTA row.
    - safety en: "A-You" → "Ayou".
    - widgets annotations: translate the "后即时" leak and wrap long intent names.
    - dc-events: date chip hit areas at 44 pt.
13. **CSS debt for handoff.** 31 `!important` audit patches are layered at the end of `proto.css`. Fold them into the component rules before SwiftUI translation, so the native build doesn't copy patches.
