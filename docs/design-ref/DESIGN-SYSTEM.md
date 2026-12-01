# 城瘾 iOS design system (owner, 2026-12-01). One system, every screen.

Owner: "The app as a whole feels like a hodgepodge, lacking a standardized and complete system." "The player version uses dark pages, while many others are light-colored." "The button sizes [must be] uniform, and the buttons should be on the pop-up windows." "Our app's overall color scheme is black, white, and gray, inspired by Revolut, but the game uses a mini-program theme." "Our universe's pop-ups should be transparent glass-like; the overall style differs across themes."

## 1. Two worlds, never mixed
- **Player app (everything a player sees outside theme play): always dark.** It never follows system light mode (`.preferredColorScheme(.dark)` at the player root). Revolut Business language: background #000, card #1C1C1E, raised #2C2C2E, hairline #38383A, primary text #FFF, secondary #8E8E93, tertiary #636366. Accent is white; colour appears only in photos, medals and data. Merchant side: always light (white/#F2F2F7), the same component shapes.
- **Theme play (story reader, station sheet, games, HUD, in-play pop-ups): route look only.** Use the look tokens from docs/design-ref/game-proto/look.js (STARDUST / PAPER / SURVIVAL / CYBER × DEFAULT / BLUE / RED / YELLOW / WHITE: bg, ink, mute, a, b, plus font, radius and cut). Nothing outside theme play uses look colours. Settlement, ranking, rating, share, passport, wallet and collection are plain player black.
- **STARDUST ("universe") pop-ups are transparent jelly glass:** almost fully transparent, light blur, a bright 1 px rim, one diagonal sheen, with the scene and star field showing through (game-proto page.css `.gm-pop` / `[data-look=stardust]`). PAPER = paper texture, SURVIVAL = weathered metal plate, CYBER = cut-corner neon panel, all per look.js.

## 2. Components (one implementation each, in App/DesignSystem)
- **Buttons: exactly 3 sizes** (L 52 pt, M 44 pt, S 32 pt), all pill-shaped (theme play: the look's radius and cut). Kinds: primary (white fill, black text), secondary (#2C2C2E fill, white text), destructive (red text on secondary), text-only. Full-width L for page primaries, M in sheets and cards, S in rows and chips. No other button shapes or sizes anywhere.
- **Actions live in pop-ups:** confirmations, choices, filters and secondary actions open a bottom sheet (detents peek/half/full, grab bar, title + ✕) or a centred modal, with the buttons pinned at the bottom of the sheet. A page has at most one primary action. Stacked sheets behave like Apple's: the parent recedes, and drill-down inside a sheet uses a nav bar.
- **Round glass icon buttons** (44 pt circle, material) for back/close/more/share over photos and maps.
- **Cards** 16 pt radius grouped-inset; **list rows** label/value with chevron; **section headers** small grey caps; **chips/segmented**; **big left-aligned titles** (large title 34 bold); **numbers** NRC-style bold italic for stats; **empty states** using the owner's illustration set (docs/design-ref/game-proto/icons.js, empty_state_*.svg); **skeleton loading**; **toasts**.
- **Typography:** SF for UI. Story body uses the single story font (Song) with `[手写]` paragraphs in Long Cang. No ad-hoc font sizes: use the type scale only.
- **Motion:** spring for sheets, matchedGeometry for card → detail, sensoryFeedback on meaningful moments, Reduce Motion fallbacks.


## 2b. Page templates and pop-up styles (owner, 2026-12-01: "the format of a first-level page, the format of a second-level page, different styles of pop-ups, variations of various pages, etc. (refer to the mini-program)")
Derive every template from the MINI-PROGRAM: read chengyinhub-xcx components/cy/* (cy-nav-bar, cy-sheet, cy-modal, cy-option-sheet, cy-toast, cy-empty, cy-tabs, tabBar), style/tokens.wxss, app.wxss, and the tab-root pages (pages/index, pages/template, pages/roam, pages/member) versus pushed pages. Then build ONE SwiftUI template per kind in App/DesignSystem and make every screen use one of them:
- **L1 first-level page (tab root):** the MP's tab-root layout. Big left-aligned title (or the MP's custom header where the MP has one), no back button, the tab bar visible, content in grouped sections, top-right round glass actions.
- **L2 second-level page (pushed):** the MP's cy-nav-bar equivalent. Back chevron, centred title, optional right actions; the tab bar hidden; bottom primary action pinned (one at most); the overlay nav variant over hero photos and maps (transparent bar, glass back button).
- **L3 full-screen flow / overlay** (play, roam live, camera, finish): no tab bar, a close ✕ on glass, immersive.
- **Pop-up styles,** one implementation each and named after the MP component: (1) cy-sheet peek/half/full (hug content; fixed only when content changes) with grab bar, title and ✕, and pinned footer buttons; (2) cy-modal centred, at most 60% height, with pinned buttons; (3) cy-option-sheet action list (destructive items red: 删除/移出/退出/注销/撤回/拉黑…); (4) cy-toast, including toast.undo for undoable destructive actions; (5) in theme play, the look-styled pop-up (STARDUST jelly glass, PAPER paper, SURVIVAL plate, CYBER cut panel). Timings come from the approved overlay spec (sheet peek 260/200, half 300/250, full 340/280 ms in/out; alert 220/140; toast 220/150; one pop-up moves at a time; no bounce).
- **Page variants,** each a template state: list, grouped detail, form (errors as red text under the field), map + bottom sheet, gallery/feed, empty (owner illustration), loading (skeleton, same shape as loaded), error + retry, guest (login prompt on write).
Write docs/design-system.md with a table: template | MP source file | SwiftUI type | example screens.

## 3. Modes share the system
City orienteering (城市定向), free explore (自由探索), roam (漫游) with fog (迷雾), and City Monopoly (城市大富翁) all use the player shell above, with route looks only inside their play surfaces.

## 4. Theme editor
Owner, 2026-12-01: "You don't need to refer to other apps. If there's a mini-program, then refer to that mini-program." The theme editor follows OUR mini-program editor (chengyinhub-xcx pages/publishkit, pages/publish/*, the template authoring screens) in structure, fields, order and copy, rendered on this design system in native SwiftUI. Keep the owner's editor rules: authors pick from templates, they don't configure; one location per game; image groups drag as one. No external app is a reference for any screen that exists in the mini-program.

## 5. Enforcement
tools/check_design_lint.py must fail on raw Color(hex)/Font sizes/custom button styles outside App/DesignSystem, and on light backgrounds in player views.
