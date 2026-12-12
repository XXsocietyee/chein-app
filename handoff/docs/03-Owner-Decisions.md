---
name: proto-review-1-feedback
description: "Owner's first review of the HTML player prototype (12-11) — 6 rules: clubs≠posts, Discord channel, roam map bg, blurred gradient bg, left large title→center on scroll, MP-style (not native) tabs"
metadata:
  node_type: memory
  type: feedback
  originSessionId: 96556e55-a880-42ba-993d-c3ba9e3dcb22
  modified: 2026-12-12T08:36:48.838Z
---

The owner reviewed artifact 285a7fdb on 12-11 and gave these rules:
1. **Clubs and posts are separate:** separate surfaces, never one mixed feed.
2. **频道 looks like Discord:** server rail, channel list, message stream.
3. **漫游 uses a map background,** as in the mini-program (pages/roam).
4. **Page backgrounds are blurred gradients,** not flat black.
5. **Titles start large at the top-left,** then slowly move to a centered small title as the user scrolls up (iOS large-title collapse).
6. **Use the mini-program's own tab design, not native segmented controls,** for the clubs tabs, the 我的 tabs, and the 模板/玩法 tabs at the top-left of the topic view.

**Why:** they want the mini-program's look where the mini-program has a distinctive design; native components only for chrome.

7. **The bottom nav copies Apple Music (iOS 26) exactly,** from the owner's screen recordings (~/Downloads, 16-56 to 16-58):
   - a mini-player capsule above the tabs shows the last game played;
   - scrolling the content up shrinks the dock to the selected-tab circle + the inline mini player + the avatar circle;
   - scrolling back expands it with an elastic spring;
   - the top edge fades out on scroll;
   - the avatar shows an online/offline dot.

   Shipped in v6 (proto/player-html cd4f96737).

8. **Review 2 (12-11):**
   - The accent is blue, not Apple Music red.
   - Apple Music is only a reference; optimize freely.
   - The dock has 4 standard tabs: 首页 / 漫游 / 俱乐部 / 帖文, plus the avatar, which expands to 频道 / 发布.
   - Collapsed tab content is centered.
   - No buttons sit above the large title on the left of root pages; they go top-right.
   - 帖文 follows Threads.
   - Add motion; use Threads and Discord as references.

   Shipped in v7 (300db9641).

9. **Review 3 (12-11):**
   - The top edge is a translucent blur, never a fade to black.
   - Tapping the avatar collapses the left capsule to a single icon (the current tab, or home), with no squeezed icons.
   - The mini player is a game card, not an Apple Music clone: the cover fades out toward the left, theme name and chapter overlaid, no next button.
   - Posts copy the owner's Threads recording (17-42-58), and the club 帖文 tab uses the same renderer (pages/channel/threads.js, P.thread).
   - The owner also shared a Discord recording (17-39-12) as the 频道 reference.

   Shipped in v8 (b4a3a8214).

10. **Review 4 (12-11):**
    - 频道 = full Discord structure: events, calendar, creating channels, categories and servers, and a link to the club.
    - 帖文 is only for posts; the template page only has themes and gameplay.
    - Transitions are smooth, with no flash.
    - Story characters open a pop-up card.
    - Badge rows scroll.
    - 漫游护照 = the mini-program exactly.
    - Hero pages show their name in the nav when scrolled.
    - Bottom CTAs are a uniform 52px.
    - Tapping the avatar opens 我的 and expands the menu.
    - Publish forms and toggles use native styles.
    - Pop-ups are glass, layered, with a full-screen type.
    - Cards use progressive blur.
    - X links are readable via api.fxtwitter.com; download media with curl and a browser UA.
    - Page overview artifact: https://claude.ai/code/artifact/3d0880a1-1f7d-4355-823d-b5b4fbf1dc18; generator in /Volumes/iOS_Dev_Drive/chein-build/overview/.

    Shipped in v9 (f0e154499).

11. **Review 5 (12-11):**
    - English mode for everything: runtime dictionary in proto/i18n.js, built by /Volumes/iOS_Dev_Drive/chein-build/i18n/merge.py from en_*.json + delta_en*.json; re-extract and translate any new copy.
    - Editor: no up/down arrows or ✕; long-press to drag, drag to the bottom to delete; text sits directly on the background.
    - Map mode is its own full-screen page.
    - Sheets use the iOS 26 round ✕ / ✓.
    - The back button is plain white unless it sits over an image.
    - The template background follows the carousel, which rotates every 3s.
    - The phone fits the window beside the review panel.
    - **Study reference videos frame by frame, with dense screenshots and motion values.** The owner said I'd missed detail; a motion study is in /Volumes/iOS_Dev_Drive/chein-build/motion-study/SPEC.md.

    Shipped in v10 (45a52d09a).

12. **12-11 late:**
    - **自由探索 ≠ 城市迷雾.** Free explore = a theme mode, "城市定向 with no set order": title on top, station cards below, pick any.
    - **City orienteering already has an app version;** reuse it.
    - **One play platform** (play-hub) launches 城市定向 / 自由探索 / 城市大富翁; fog stays separate.
    - **Tab bar:** clear glass bar; the selected tab is a black see-through well (Telegram).
    - **Feature gap report:** /Volumes/iOS_Dev_Drive/chein-build/gap/FEATURE-GAPS.md.

13. **12-12:**
    - **Dynamic Island everywhere:**
      - Live Activities: route and timer.
      - Banners: messages, friend invites, team-ups.
      - Tap / long-press to expand; swipe left/right to switch; swipe up to dismiss; drag down to open.
    - **Long-press and swipe from the owner's videos:**
      - Swipe rows reveal actions; a full swipe deletes.
      - Long-press lifts the item with a glass menu (Discord adds reactions).
      - Long-press on ＋ fans out actions.
      - Implemented in pages/core/zz-ix.js.
    - **Theme and template config forms must be clear:** step-guided wizards (pages/topic-template/wizard.js).
    - **Signature moments (ADA, /Volumes/iOS_Dev_Drive/chein-build/ada/ADA-GAP.md):** 落印 zz-seal.js, 雾散 zz-mist.js, 回放 zz-replay.js.

    Shipped in v13 (3fad9c196).

14. **12-12 decision:**
    - Keep refining the HTML prototype only, until it meets Apple Design Award standard and the owner verifies it.
    - No SwiftUI work until then ("otherwise the app version will also have issues").

15. **Brand name (owner, 12-12):**
    - The name is **城瘾**; 城印 is wrong. Use 城瘾 in every player-facing string.
    - The seal glyph 印 alone is still fine.
    - English brand: "Chein".

16. **Reuse finished games (owner, 12-12):**
    - City Monopoly (artifact 3b143cde), Mist (05ffd88a) and City Orienteering / theme world (ff192e6c) are DONE. Never re-create them.
    - They are embedded as-is under proto/games/ via pages/core/zz-games.js, opening full screen from the play platform.
    - Free-explore stations open as a CENTRED pop-up card; in play, pop-ups are centred.

17. **12-12 late (v17):**
    - English must be localised, not literal (pages/core/zz-en.js + i18n/delta_en_zz_override.json).
    - 继续游戏 mini player only on 首页 and 漫游.
    - Post feed, post detail and compose share the Threads template: the dock hides on scroll; a ＋ replaces it (not on compose).
    - 我的 has 4 tabs: Profile / Achievements / Posts / About.
    - Home scrolls down into the feed; it doesn't push a new page.

18. **12-12 pop-ups follow Revolut:**
    - No text-only / blue-text pop-ups.
    - Use a dark rounded card: optional icon, bold title, grey explanation, then full-width pills (white primary, grey secondary).
    - The owner's refs are IMG_1675/1680/1706 in ~/Downloads. Never commit IMG_1691 (it shows a personal email).
    - Implemented in proto.js openDialog/openActionSheet (`rv-*` classes).
    - Titles must never be obstructed; the scrolled nav bar is solid glass.
    - **Primary buttons are white with black text everywhere** (owner 12-12; this overrides the earlier "blue" request, and blue stays only as the accent).

19. **12-12 ADA rounds:**
    - Award audits live in /Volumes/iOS_Dev_Drive/chein-build/ada/ (AUDIT-3.md, AUDIT-4.md). R4 scored 28/6/0 of 34 screens.
    - v21–v22 added first run (onb-*), impact-month/impact-memory, safety-share/privacy-nearby, widgets-gallery and edge swipe-back.
    - Open: Mist opens on its passport/stats panel, and a deep-link change needs the owner's OK. Also open: physical spring motion, visual-system consolidation and a haptics helper.

20. **12-12 review (overrides earlier items):**
    - **Large titles:** they sit on the same row as the right-hand nav icons. Hero/header bars use translucent blur, never solid black.
    - **漫游:** the avatar is removed (reverses item 16's exception). The 漫游护照 pane has no 继续游戏.
    - **继续游戏:** on home it shows only after scrolling into the feed.
    - **Templates page:**
      - only a search icon top-right; no search bar, no bell or ＋;
      - the publish ＋ works like posts: the dock hides on scroll and ＋ appears;
      - 3D square 主题/玩法 icons as large Telegram-style tabs;
      - more vertical spacing.
    - **Pushed pages on plain dark backgrounds:** plain back chevron, never a glass circle. Never overlap titles.
    - **Messages:** one 消息 list, no tabs; inbox and outbox together.
    - **我的 → 帖文:** shows drafts and published posts inline; no compose.
    - **Settings:** more spacing.
    - **Channel opened from a club:** has a back button.
    - **Publishing:** publish-topic, publish-template and template-editor follow the mini-program layouts, not wizards (reverses item 13's wizard).

21. **12-12 late (owner frustrated that fixes weren't checked against Apple refs):**
    - **Top edge = iOS 26 scroll edge:** progressive blur plus a tint that fade out over about 60pt; no bar, no hard edge.
    - **Root title row:** centred with the right icons at Apple Music's height (≈76pt on an 874pt phone).
    - **漫游:** 附近活动 must clear the mini player.
    - **Templates 主题/玩法:** Telegram folder tabs (glass capsule, count badges, dark pill → lens on switch). NO 3D icons (reverses item 20).
    - **Process:** measure from the owner's recordings in ~/Downloads (ScreenRecording_12-11-2026 16-56…19-43) before claiming a fix.

22. **12-12 late, continued:**
    - Sheets with forms, or taller than the medium detent, open full screen (Revolut/Trip Way style).
    - play-session/orienteering = the embedded theme-world game (its text reveal + map effects).
    - Collapsed-dock tab tap only expands the dock (no jump to top).
    - No sub-labels like 本城推荐 next to section titles.
    - 漫游护照 pane is plain black.

23. **12-12 latest:**
    - No scrolling centred pop-ups: they become the full-screen (Revolut) style.
    - **Free-explore shop tap:** the mini-program .fx-hero 3D card (pages/play/index.wxml ~l.800), in pages/gameplay/zz-fe-hero.js. The card flies from the tile, spins, floats and can be dragged to turn; the body rises behind it.
    - No ＋ on the ticket wallet.
    - 查看我的主页 opens 我的.
    - The free-explore cover is full bleed.
    - **Mini-program source for checks:** /Volumes/iOS_Dev_Drive/Archives/mac-cleanup-20261210/mp/chengyinhub-xcx.

24. **Avatar menu (owner 12-12, after I broke it):**
    - With the dock expanded, 频道/发布 switch pages and the menu stays expanded.
    - Only tapping Home collapses it and goes home.
    - The "collapsed tap only expands" rule applies only to the scroll-collapsed (mini) dock.
    - Don't change working behaviour without being asked.

25. **12-12 night:**
    - The 选择玩法 picker follows the mini-program node-game-catalog: 全部 tab, BASE_GAMES order, grey icons, no 九宫格.
    - All close buttons are one 40pt glass circle.
    - The dock's right capsule matches the left; publish uses a paper-plane icon.
    - Player-chosen blurred background for 我的 and 帖文 (pages/core/zz-bg.js).
    - The clubs background follows the visible tab's top club; the channel background follows the selected club.
    - The 我的 root title is 主页.
    - City switch is a compact bottom sheet (zz-citysheet.js).
    - Channel button label is 活动 with no count.

26. **Spacing (owner 12-12):** follow Revolut's rhythm, and err roomier.
    - 62pt rows.
    - 22pt card radius.
    - 16pt between cards.
    - 30pt above sections.
    - 58pt fields.
    - Implemented as a token block at the end of proto.css; it applies to the theme and gameplay forms too.

27. **Design standards doc (12-12):** https://claude.ai/artifact/EswtDyzqXuS2de1Ap2k4Mg (Claude Doc "城瘾 Design Standards").
    - Research notes: /Volumes/iOS_Dev_Drive/chein-build/ada/DESIGN-STANDARDS-RESEARCH.md.
    - Settings pages are solid black.
    - The prototype is copied to ~/Desktop/城瘾-player-prototype.

**How to apply:** check every new player page against these six rules before showing it. Related: [[donut-decision]], [[liquid-dark-style]]
