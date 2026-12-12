# Instructions for the coding agent (Cursor)

You are building the native iOS app **城瘾 (Chein)** in SwiftUI so that it looks and behaves **exactly like the HTML prototype** in this folder. The prototype is the approved design; your job is a faithful, clean native implementation — not a redesign.

## Read first, in this order
1. `README.md` — what is in this folder.
2. `docs/02-HTML-to-SwiftUI-Handoff.md` — the process you must follow (freeze spec → design system → screens → 1:1 verify).
3. `docs/01-Design-Standards.md` + `design-system/tokens.json` — every value you may use.
4. `docs/03-Owner-Decisions.md` — the owner's binding decisions. Later numbered items override earlier ones. Never contradict them.
5. `motion-study/SPEC.md` — measured motion.

## Ground truth

**First step:** if `reference/` does not exist yet, run `bash tools/render-all.sh` (needs Google Chrome + Node 22; ~10–15 min). It renders every page × state in zh and en from `prototype-html/`.

- **Visual truth:** `reference/zh/` and `reference/en/` — one PNG per page × state (and per page sheet), rendered at 402 × 874 pt @2x from the prototype. File name: `<page-id>__<state>[__sheet-<name>].png`.
- **Page catalogue:** `reference/pages-zh.json` — every page id, title, area, states, sheets.
- **Behaviour truth:** `prototype-html/index.html` (open in a browser; right panel jumps to any page/state; `#/<page-id>` deep-links; `?lang=en`). Click everything — the interactions in the HTML are the spec (springs, swipe-back, sheet drag, card zoom, long-press menus, haptic cue labels under the phone).
- **Implementation reference:** `prototype-source/` (`pages/**` per area; each page is `Proto.page({ id, states, nav, sheets, render, bind })`), `design-system/proto.css`, `design-system/proto.js` (springs `P.spring`, haptics `P.haptic`, navigation, gestures).
- **Latest audit:** `audits/AUDIT-5.md` (what was fixed last; anything still listed as open is a known gap — implement the corrected behaviour, not the bug).

## Non-negotiable rules
- Build `CheinDesign` (Swift package) first from `tokens.json`: fonts (SF Pro + Dynamic Type), colours, spacing, radii (continuous), glass (`.glassEffect`), springs (`.spring(response:dampingFraction:)` with the numbers in tokens.json), haptics (`.sensoryFeedback`, seven names), capsule geometry, and the components listed in the handoff doc. Every component gets `#Preview`s for all states.
- Screens use **only** CheinDesign — no raw numbers, colours, fonts or animations in feature code.
- Use system behaviour where the prototype imitated it: NavigationStack push + interactive swipe-back, `.navigationTransition(.zoom)` for card→page, `.presentationDetents` sheets, large titles, scroll-edge effect, Live Activities for the island, WidgetKit for widgets.
- Do **not** port the CSS: ignore the `!important` patch blocks at the end of proto.css, iframe/zoom hacks, tour mode, the review panel.
- Strings via a String Catalog (zh source + the English in `prototype-source/i18n.js`, which is real localisation, not literal). Brand: 城瘾 / Chein, never 城印.
- No UI sounds. Haptics only.
- The three finished games in `prototype-source/games/` are reused (WKWebView bridge or later native ports), not redesigned.

## Definition of done for each page
1. Matches `reference/<lang>/<page>__<state>.png` within 1 % pixel difference outside photos (snapshot test), layout within 1 pt.
2. Every tap target ≥ 44 pt, pressed state on touch-down, the same result as in the HTML, the same haptic name.
3. All states implemented and previewed; zh and en both correct.
4. Dynamic Type to AX5, VoiceOver labels, Reduce Motion and Reduce Transparency behave as in the standards.

## Suggested order
Tokens → motion/haptics → primitives (button, row, field, glass close, capsule) → containers (group, sheet, Revolut card, toast) → dock + mini player + large title + scroll edge → the 7 root tabs (home, roam, clubs, post-feed, template, me, channel) → pages one tap away → sheets/pop-ups → first run (onb-*) → free explore + 3D shop card + seal → everything else in `pages-zh.json`.

## Regenerating references
Run `bash tools/render-all.sh` again after any prototype change.
