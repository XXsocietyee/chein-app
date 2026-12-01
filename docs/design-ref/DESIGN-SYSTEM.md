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

## 3. Modes share the system
City orienteering (城市定向), free explore (自由探索), roam (漫游) with fog (迷雾), and City Monopoly (城市大富翁) all use the player shell above, with route looks only inside their play surfaces.

## 4. Theme editor
Owner, 2026-12-01: "You don't need to refer to other apps. If there's a mini-program, then refer to that mini-program." The theme editor follows OUR mini-program editor (chengyinhub-xcx pages/publishkit, pages/publish/*, the template authoring screens) in structure, fields, order and copy, rendered on this design system in native SwiftUI. Keep the owner's editor rules: authors pick from templates, they don't configure; one location per game; image groups drag as one. No external app is a reference for any screen that exists in the mini-program.

## 5. Enforcement
tools/check_design_lint.py must fail on raw Color(hex)/Font sizes/custom button styles outside App/DesignSystem, and on light backgrounds in player views.
