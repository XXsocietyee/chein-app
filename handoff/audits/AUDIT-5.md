# 城瘾 Chein: final pre-native audit, round 5 (interactions and feedback)

*2026-12-12. Target: `http://127.0.0.1:8766/test.html?phone`, a bundle of `app/proto` at HEAD `f315fb2d9` (proto v34). Judged against:*
- *owner rules 1–27 (`proto-review-1-feedback.md`; later items override earlier ones);*
- *`DESIGN-STANDARDS-RESEARCH.md`;*
- *open items from `AUDIT-4.md`;*
- *the apple-design-review lenses (accessibility → conventions → craft → interaction → writing).*

*This audit only reads the code. Nothing in `app/proto` was edited.*

## Method and evidence (`ada/audit5/`)

| Pass | What it did | Output |
|---|---|---|
| **1. Declarative crawl** | Headless Chrome over CDP (`tools/crawl.mjs` + `tools/probe.js`). It rendered every registered page × every state × every page sheet, plus the 29 global sheets: 213 pages, 1,384 states, 331 sheets, **1,715 renders**. On each render it enumerated every tappable (button, role, `data-*` action, input, or `cursor:pointer`): **13,550 tappables**. For each one it checked the `data-push`/`data-tab`/`data-sheet` target exists, the hit size in pt, whether an `:active` rule matches, and whether icon-only controls have an aria-label. | `decl-zh.json` |
| **2. Click test** | Every tappable *without* a declarative action was actually tapped (pointerdown/up/click) on the 7 roots, all ≤1-tap pages and the named first-run, impact, widgets, game and free-explore pages (all their states and sheets), and on the first state of every other page: **680 renders, 1,477 taps**. Effects recorded: navigation, sheet, pop-up, toast, DOM, scroll, haptic. | `click-zh.json`, `click-analysis.txt` |
| **3. Re-verification** | 377 suspected dead taps were re-run with longer waits and an element-level diff (`tools/verify.mjs`), then a targeted re-check (`tools/target.mjs`, `target1.json`). This removed false positives: already-selected tabs, text inside rows, effects outside the sheet, and the 300 ms media double-tap timer. | `dead-verified.json`, `dead-final.json` |
| **4. en sweep** | Every page in `lang=en`: CJK leaks, nowrap truncation, render errors. | `text-en.json` |
| **5. Simulator** | Simulator 618846E7: 64 Safari frames covering the roots (zh and en), 33 secondary pages, the 3 pop-up types, 7 sheets and 8 en pages. | Montages `zh_roots_a/b.jpg`, `en_roots_a/b.jpg`, `m1…m12.jpg`, crops `crop_roam.png`, `crop_me.png`; raw frames `raw/*.png` |

**Limits**
- The games (`monopoly`, `city-fog`, `play-session`/`orienteering`/`orient-world`) are `<iframe>` builds, so their inner taps were not crawled.
- Long-press, swipe and edge-swipe were judged from code (`zz-ix.js`, `proto.js`). In Safari a left-edge swipe triggers Safari's own back gesture.
- `?phone` in Safari gives the phone ≈730 pt of height, not 874 pt (same caveat as AUDIT-4).

## Counts

- Pages: **213** (1,384 states, 302 page sheets + 29 global sheets).
- Tappables enumerated: **13,550**. Declarative targets that do not exist: **0**.
  - Every `data-push`, `data-tab` and `data-sheet` resolves.
  - No "页面未完成" toast fired anywhere.
- Broken JS targets ("未定义的弹层"): **1 target, on 4 rows plus the map pins** (`roam-map`, `poi` sheet).
- **Confirmed dead taps** (styled tappable, with a press state or `role="button"`, and no result): **9 distinct, plus 1 systemic** (the ✓ on form sheets). The P0 table lists them all.
- Placeholder ("echo") toasts, where the toast just repeats the button's own label or a stat value: **≈30 controls**.
- Toast-only taps in total: **183 on 69 pages**. Most are fine stand-ins for system hand-offs (camera, Maps, Wallet). The ones that are not are listed under P1.
- Hit targets under 44 pt in at least one axis: **1,504 instances**. The big ones:
  - the plain back chevron is **36×44 on 181 pages**;
  - the sheet grabber is 23 pt tall;
  - the post action row is 32 pt tall (padded to 44 only on social pages);
  - steppers are 44×32 (27×32 on `topic-pricing`);
  - calendar month arrows are 32×32;
  - text links such as 重试 and 开启 are 27×18.
- Tappables with no `:active` press rule: **1,534 instances**. Most are `div.grab`, `.link` buttons, calendar days, steppers and chips outside `.chips`.
- en: 63 of 212 pages still show CJK. About 20 of them are real untranslated template strings; the rest are avatar initials and glyph badges. 18 pages truncate text with nowrap ellipsis.
- Render errors: **0**.

## Verdict

**Not yet ready to freeze for native, but close: about one focused day of fixes.**

The navigation layer is solid:
- every declared target exists;
- push, pop and edge-swipe use real springs with velocity hand-off;
- sheets drag;
- `P.haptic` exists with a reviewer cue;
- Reduce Motion and Reduce Transparency are both wired.

The gaps are all at the leaves, and they are exactly what a native port copies blindly:
1. **The sheet ✓ looks enabled while its form is invalid.** This is systemic.
2. **The game back button sits bottom-left over game content.**
3. **One broken sheet on the map page.**
4. **≈30 "echo" toasts that are really dead taps.**
5. **No undo on destructive swipe/menu deletes.**
6. **Haptics are missing on the three gestures that need them most:** long-press lift, swipe-delete and toggles.
7. **The 36 pt back target.**

Several AUDIT-4 items are still open:
- onb-location copy under the CTA;
- the onb-account launcher;
- the city-% fixture, now shown twice on one screen;
- void maps;
- the green 出发;
- the impact sub-label.

Visual language on the roots is strong and consistent (see `zh_roots_*.jpg`):
- large titles on the icon row;
- MP-style tabs;
- Telegram folder tabs on 模板;
- a solid-black settings page;
- white primaries;
- one 40 pt glass ✕ in the main sheets.

---

## P0: broken, dead or obstructed (fix before handoff)

| # | Page id | Problem | Where | Fix |
|---|---|---|---|---|
| 0-1 | `roam-map` › 列表 sheet (`ro-list`) | Tapping any of the 4 据点 rows (河畔咖啡 / 外滩源 / 老门柱 / 巷口豆浆) shows the toast **"未定义的弹层：poi"** and closes the sheet. The `poi` sheet exists only on `roam-session`. The map pins (`pinSheet:'poi'`) are affected the same way on any page that reuses the map without that sheet. | `roam-journey/zz-roam-opt.js:93` (rows use `data-rjact="sheet" data-name="poi"`) and `:124` (roam-map only receives `ro-list`) | At `:124` also copy `poi: (c) => P.pages['roam-session'].sheets.poi(c)` into the roam-map sheets (and into any other page that renders `RJ.map` with `pinSheet:'poi'`). |
| 0-2 | **Every form sheet with the iOS 26 ✓** (≈120 sheets; verified on `my-projects` › 申诉 `appeal`) | The blue ✓ is shown and enabled while the sheet's primary button is `disabled` (for example, before the appeal text is typed). The tap calls `primary.click()` on a disabled button, so nothing happens: no shake, no hint. The report sheet also opens with reason 1 preselected and an active ✓ (`sh_report-reasons`). | `clubs-a/00-shared.js:413-419` | Mirror the primary's state: `ok.disabled = primary.disabled`, with a MutationObserver on `disabled`, styled at 40% opacity. On a tap while disabled, run `P.haptic('warning')` and focus the first invalid field with its inline hint (standards §5 Fields). Start report reasons unselected, with ✓ disabled until one is picked. |
| 0-3 | `play-session`, `orienteering`, `orient-world`, `monopoly`, `city-fog` (embedded games) | The shell back button is pinned **bottom-left (left 12, bottom 28)**, over game content: it covers the `封信` row and its title in play-session (`m5.jpg`), touches 图鉴 in city-fog, and sits under the 拍照 / map controls in monopoly (`m4.jpg`). This breaks "titles never obstructed" and the one-back-position convention. Open since AUDIT-4. | `proto.css:629` `.gm-back`; `core/zz-games.js:11` | Move it to the standard top-left glass circle: `top: calc(env(safe-area-inset-top) + 8px)`, `left: 16px`, 44 pt hit. Inside a game it is an image-backed glass circle (rule 11). Or hand back control to the game's own HUD back where one exists. |
| 0-4 | `channel` › 合作邀请 sheet (`invite`) | The event `.pcard` (date + 外滩夜行, 348×150) has press-scale and cursor but no action. | `channel/im-list.js:56` | Add `data-push="topic-detail"` with the topic params. Or drop `.pcard` for a non-interactive class. |
| 0-5 | `channel-info` (state `owner`) › 成员 | The player's own avatar has `role="button"` with no action. Tapping 探索者 does nothing. | `channel/channel-admin.js:118` (`k==='me'` gets no `CH.act`) | For `me`, add `data-tab="me"` (rule 23: 查看我的主页 opens 我的). Or remove `role="button"`. |
| 0-6 | `channel-chat` (state `keyboard`) | The blue **发送** key on the mock keyboard does nothing (the composer's ↑ works). | `channel/_shared.js:890` (`.channel-kb` mock keyboard) | Route it to the same send action as the composer ↑. Also make it the system grey/white return key: a blue key breaks "no blue buttons". |
| 0-7 | Global share sheet (`?sheet=share`; used by post, club and topic share) and `teamInvite` | 微信好友 / 朋友圈 / 复制链接 / 保存图片 toast **their own label**: tapping "复制链接" says "复制链接". These are dead taps disguised as feedback. | `data.js:58`; `clubs-b/team.js:69` | Use outcome toasts with the right haptic: "已复制链接" (+`success`); "已保存到相册"; "正在打开微信…" for app hand-offs. `aa-poster.js:59` already does it right; reuse its mapping. |
| 0-8 | All string-item action sheets (for example the post ⋯ `?pop=asheet`) | String items become `{t, toast:t}`, so 分享到… toasts "分享到…" and 不感兴趣 toasts "不感兴趣". "分享到…" should open the share sheet. | `proto.js:586` (`openActionSheet`: `typeof it==='string' ? {t:it, toast:it}`) and the same in the menu morph at `core/zz-ix.js:219` | Ban string items. Map 分享到… → `{sheet:'share'}`, 复制链接 → `{toast:'已复制链接'}`, 不感兴趣 → `{toast:'将减少此类内容'}`, and 举报 → `{sheet:'report-reasons'}` (as `threads.js:268` already does). Add a lint: `throw` in dev if an item has no action key. |
| 0-9 | Long-press context menu (posts, tickets, channels, cards, messages) | Items echo their label ("收藏", "预览", "标为已读", "静音频道", "回复", "标记"). **频道设置** only toasts. Destructive items (**删除**, **申请退款**) fire immediately with no confirm or undo. | `core/zz-ix.js:136-142` (menus), `:185-187` (handler) | Give every item a real action: 频道设置 → `push dc-channel-settings`; 出示核销码 → `push ticket-detail`; 回复 → focus the composer with a quote; 预览 → the card zoom. Route 删除 and 申请退款 through a danger dialog. Use outcome toasts ("已收藏" with an undo pill). |
| 0-10 | Swipe-to-delete rows (messages, order-list, dc-notify) | A full swipe deletes at once and says "已删除 · 可在设置里恢复". There is no undo and no haptic at the delete threshold. | `core/zz-ix.js:122` | Show a 4 s toast with an **撤销** pill that re-inserts the row. Fire `P.haptic('medium')` when crossing the full-swipe threshold (`sw-full`) and `warning` on commit. |

## P1: inconsistent feedback or interaction

**Feedback and haptics**

1. **Haptics coverage.** `P.haptic` is called in only about 25 places.
   - These moments are missing it:
     - long-press lift (`zz-ix.js:156 open()` → `medium`);
     - context-menu pick (`selection`);
     - every `.toggle` / `data-toggle` (`proto.js:631` → `selection`);
     - steppers and pickers (`selection`);
     - purchase and sign-up success pop-ups (`success`);
     - like, follow and join (`light`).
   - The seal fires `success` (`gameplay/zz-seal.js:79`), but standards §3 says **`heavy` then `success`**, and `heavy` is not in the `MAP` at `proto.js:493`, so it falls back to `light`. Add `heavy`.
   - `GP.haptic` (`gameplay/_common.js:62`) is a separate island pulse that never reaches `P.haptic`. Make it call `P.haptic('light')`.
2. **The success pop-up says 取消.** On 报名成功 (`?pop=done`) the second pill reads **取消**, but there is nothing to cancel. `openActionSheet` always appends `取消` (`proto.js:588`). For `icon:'ok'` cards, use "好" or "完成", or no second pill.
3. **Toggle toasts are non-native.**
   - `data-toggle="已关注"` etc. toast on, and toast **"已取消"** on off (`proto.js:631`). That is ambiguous: cancelled what?
   - iOS toggles never toast. Keep the toasts only on follow and save buttons, with specific copy ("已取消关注" / "已取消收藏").
4. **`data-busy` without `busyThen`** ends in a generic toast "完成" (`proto.js:620`). Require `busyThen`, with an outcome toast or a state change.
5. **Stat tiles toast their own value.**
   - Affected: club-detail 3 项目 / 128 游玩人次 / 97 完成人次 / 75.8%; club-customer-detail; user-profile 获赞; club-topic-detail chips 经典定向 / 本场 24 人; friend-profile badges.
   - Either push to the list they count, or make them non-interactive (no cursor, no `:active`).

**Interaction and state**

6. **free-explore**
   - (`m4.jpg`) Chapter 2 shows **已预约** and still offers an enabled white **预约**. Disabled-state logic is missing: once booked, show 改期 / 取消预约.
   - In state `reserve`, the store pick buttons are all `btn primary small` with no selected style (`free-explore.js:28,38`). Add `.sel` (white) vs secondary for the rest.
7. **Disabled CTAs that toast their own label.** 活动已取消 (activity-detail), 活动已结束 (official-detail), 报名已截止 (checkout) and 暂不可购买 (market-pass) are `data-toast` buttons that echo themselves. Render them `disabled` at 40% opacity, with the reason as grey text under the pill (standards §5: "disabled states explained").
8. **hs-filter** (`sh_hs-filter.png`) has two confirms: the blue ✓ in the header and 重置/搜索 pills at the bottom. Keep the ✓ (or the pills), not both. The date wheel rows in `hs-date` cannot be tapped to select; make them scroll-to on tap.
9. **Chip filters don't filter.** `initControls` `.chips` only toggles `.sel` (`proto.js:265`). The template tag row (全部 / 城市探索 / 生存逃脱…) and the search-results / order chips change the highlight but not the list.
   - Filter by `data-tag`, or at least swap to a skeleton and show the empty state for tags with nothing in them.
10. **Pressable-looking non-actions.**
    - `.cell` and `.lrow` get a press highlight (`proto.css:950`) even when the row is static: dc-event 时间 / 每周重复, journey-promo ledger rows, free-explore:catalog rows, safety-share 对方能看到 rows, template-detail reviews, toggle rows.
    - Fix: `.cell:not([data-push],[data-sheet],[role=button],:has(.chev)):active{background:none}` and no `cursor:pointer`. 128 inner text nodes inherit `cursor:pointer` from such rows.
11. **Back target.** `.glass-btn.plain{min-width:36px}` gives a 36×44 hit on 181 pages (`proto.css:453`). Use `min-width:44px` and keep the 24 pt glyph left-aligned with padding.
12. **Small targets on high-traffic pages.**
    - Post ⋯ `.mk` is 28×28 (post-feed, post-detail, club-detail).
    - `.th2-acts` buttons are 32 pt tall. They are padded via `channel/zz-fix.js:24`, but only on social pages; club-detail is covered and template-detail is not.
    - Steppers 减少/增加: 44×32 (club-event-ops, topic-detail#buy, theme-editor); **27×32** on topic-pricing.
    - Calendar ‹ › 32×32 (dc-events, dc-calendar, publish-topic#tto-date); date chips 36 pt (dc-events, still open from AUDIT-4).
    - `button.link` 重试 / 开启 / 查询结果 / 要个提示 at 18 pt tall (home, roam, invoice-*, play-kit, poi-challenge).
    - Radios `.ticketing-a-radio` 22×22 (checkout).
    - Call buttons `.clubs-b-call` 34×34.
    - Fix: one global `::after{inset:-8px}` hit expander for these classes.
13. **No press state.** These have no `:active` rule: steppers, calendar days, `.link` buttons, `.roam-journey-msgbtn`, `.rx` ✕ in tto sheets, `.clubs-b-call`, `.th2-av`, `.mk`, and chips outside `.chips`. Extend the global rule at `proto.css:948` to `:is(.link,.stepper button,[class*="-cal"] button,.chip,.mk,.rx)`.
14. **Close-button variety.**
    - There are 7 ✕ classes: `ios-x`, `sh-x`, `tt-gx`, `glass-btn`, `rx`, `gameplay-sheetx`, `roam-journey-qrx`. They match visually at 40 pt, so collapse them into one component before SwiftUI.
    - Remove redundant full-width **关闭** pills under a ✕: journey-report#nodephoto, my-projects#audit, poi-detail#photo, topic-detail#photo, topic-merchant-info#progress, play-session#lightbox.
    - `club-group-code` uses a 36×44 glass ✕.
    - `home#hs-date` uses a text **取消** link (31×21).
15. **Blue text buttons** (rule 18 / standards: "never blue text buttons"):
    - city-picker **重新定位** (`home-search/search.js:191`);
    - notifications **全部标为已读** (legacy page);
    - post-detail **城市夜行 · 5,143 篇帖文** link;
    - the blue mock-keyboard 发送.
    - Use white `.link` or a secondary pill.
16. **Roam layout** (`crop_roam.png`).
    - Map pins (★, the route pin) draw over the **附近活动** header row and get clipped by the card edge.
    - The nearby cards sit under the mini player at rest (rule 21: "附近活动 must clear the mini player").
    - Fix: clip pins to the map region above the section (`.§mapwrap{overflow:hidden}`, or z-index under the sheet) and add `padding-bottom` ≥ mini player + dock (≈150 pt) to the scroller.
17. **我的** (`crop_me.png`) has the same issue: the section after 我的订单 has its title under the dock at rest, and "管…" peeks out to the right of the dock. Reserve the dock height at the end of the scroll.
18. **One number per fact.** `roam-map` shows **已点亮 46%** in the chip and **16.9% 城市点亮** in the ring on the *same screen* (`m8.jpg`). Fog says 1.7%, widgets 17.4%, recap 12.9% (AUDIT-4 P1-2, still open). Read one `P.data.city.lit` everywhere.
19. **onb-location** still puts the 始终 · 可选 row under the sticky CTA at rest (`m6.jpg`, en too). **onb-account** still opens on a three-grey-button review launcher (AUDIT-4 P1-3 and P1-4).
20. **impact-month** has the sub-label "本月 4 家" beside 你光顾的独立小店 (rule 22: no sub-labels) and orange numerals (AUDIT-4). **impact-memory** is still dots on a void.
21. **Reply composer** on `post-detail` floats over the 最相关 row with no scroll-edge band. **profile-edit** has a sticky 保存 pill over the 手机号 group. Add the mirrored bottom scroll-edge blur (standards §4) behind floating composers and CTAs.

**English (`text-en.json`)**

22. Real template leaks:
    - official-detail: "No. 1 段· about 30 min";
    - market: "含 3 works";
    - dc-event: "由 Lao Chen Start", "12日· 19日";
    - xmas-hunt and journey-xmas-city: "16:00 Go ， Blue hour 亮灯", "about 36 **pts**" (minutes rendered as points);
    - growth: "Today 再走 1 stop就能保持";
    - report-list: "预计 Dec 12, 18:00 前给出结论";
    - dc-*-create: "在 Bund Night Walk Club 中";
    - journey-promo: "3 笔";
    - login: "和";
    - badges / p3-badge-wall: "共 8";
    - weekday headers 一…日 on dc-calendar and roam-passport.
    - Fix: add keyed templates to `delta_en_zz_override.json` and rerun `merge.py`.
23. Copy:
    - en post-detail nav says "**Posts**" for a single post; use "Post".
    - Glyph badges use Chinese initials in en (play-recap 游/定/点/章, merchant-intro 咖/书, marketing). Use SF-style symbols or Latin initials.

## P2: polish

1. **Orphan pages** with no route in: `club-mine`, `journey-landing`, `journey-promo`, `onb-account`, `play-circle`, `theme-picker`. Legacy `im-list` and `notifications` are redirect-only (`channel/zz-messages.js:266`). Unregister them, or mark them review-only so the native team doesn't build them.
2. **Demo affordances visible to players.**
   - The labels （演示）店员已扫码 (`play-merchant.js:19`), （演示）队长已放行 (`play-session.js:186`), （演示）解开 (`city-fog.js:35`), 看赛季结算（演示） (`monopoly.js:211`), and 撤销入场（演示） (`ticketing-b/zz-opt.js:138`) sit in player UI.
   - The roam speed toast "演示速度" also shows.
   - Fix: move them behind the review panel, or tag `data-demo` so native skips them.
3. **Visual-system debt.**
   - 70 overshoot `cubic-bezier(…,1.x,…)` easings remain (standards: retire them for `P.spring` / `linear()`).
   - 33 distinct radii, including 2/3/5/9/14/15/18/20/24/26/30/31/34/36/37.
   - 36 font sizes, including 10.5 px for the mini-player caption (`proto.css:237`).
   - 314 `backdrop-filter` declarations.
   - Snap all of these to the token scales before SwiftUI.
4. **Emoji section icons** (📖 简介, 🎮 规则) on template-detail. Use SF-style line glyphs (standards §2 Iconography).
5. **The create-theme sheet** shows grey "新建主题 / 主题名称" on the bright swatch colour. That is low contrast; compute `--ct-ink` for the placeholder too (it already exists for text, `proto.js:569`).
6. **roam-map shows the dock with 首页 lit** when it is opened from outside 漫游. Map mode is its own full-screen page (rule 11), so hide the dock (`tabbar:false`), or light 漫游.
7. **Home menu copy:** "成为俱乐部" (`core/roots.js:38`) reads as "become a club". Use 创建俱乐部 / 成为主理人, to match settings' 成为俱乐部主理人.
8. **Possibly overlapping expanded hit areas.** The `::after` hit expanders in `channel/zz-fix.js:24` make `.dc-cath` (category toggle) and `.dc-catadd` (＋ create) adjacent. One crawl tap on the 信息 header opened dc-channel-create. Check on device that the ＋ hit area does not overlap the category title.
9. **A stray toast fires after navigation.** The toasts "已成为俱乐部主理人" and "已送达 26 人" appeared on later pages during automated navigation, which means delayed toast timers in club forms (`clubs-a/forms.js:105`) survive a back. Guard them with `if (!root.isConnected) return`.

---

## What works (keep it)

- **Navigation** is fully declarative, and every target resolves (0 missing across 13,550 tappables).
- **Physics.** Push and pop zoom out of the card. The edge swipe tracks 1:1 with velocity projection and can be grabbed mid-settle, and a card page shrinks back into its card (`proto.js:400-456`).
- **Sheets** drag with rubber-band and dismiss by projection (`proto.js:458-485`).
- **Forms that are too tall auto-promote to full screen** (rule 22, `proto.js:547-553`).
- **Pop-ups:** the Revolut dark card with a white primary and a red-text danger primary (`pop_dialog`).
- **Roots:** large titles on the icon row, MP-style underline tabs, Telegram folder tabs with count badges on 模板, a solid-black 设置 with ≈62 pt rows, Rockbund in en, and white 52 pt CTAs everywhere.
- **First run:**
  - the hold-to-stamp ring with a VoiceOver path;
  - deferred sign-in;
  - Reduce Motion reaching `P.spring` and the WAAPI zoom;
  - Reduce Transparency wired (`core/zz-flow.js`).
- **Messages** are now one list with its own swipe actions (`zz-messages.js`), as rule 20 requires.
