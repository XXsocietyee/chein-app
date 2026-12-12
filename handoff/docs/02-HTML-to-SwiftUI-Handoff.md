# 城瘾 HTML → SwiftUI handoff

Live version (comment and edit): https://claude.ai/artifact/QcizeYgGtN7XegLrBPPYYL · 2026-12-12

## The method at a glance

The most efficient route to a 1:1, clean native app is to treat the HTML prototype as a frozen, machine-readable specification and to verify every screen against it by snapshot diff — never to port its code.

```
1 Freeze the spec ──▶ 2 Design system ──▶ 3 Screens ──▶ 4 Verify 1:1 ──▶ merge
  tokens.json,          tokens, springs,     one page spec     snapshot + layout diff,
  components, page      haptics, components  per pass,         motion, interactions,
  specs, strings,       + previews           parallel lanes,   accessibility
  reference renders                          roots first         │
                                                  ▲──────────────┘ a failed diff goes back to the screen, never to the spec
```

The design system is built once and every screen is assembled only from it; fidelity is proven per page before merge.

## Step 1 — Freeze the spec

Treat the HTML as a measured specification, not as code to copy: extract every value once, by script, into files the native build reads. Nothing is re-measured by eye.

1. **Tokens → `design-system/tokens.json`** (already extracted in this folder): type scale (12–34), radii (8–28, pill, sheet 38), spacing (16 side, 16 card gap, 30 section top, 62 row, 58 field, 52 CTA), colours, the three glass levels, spring presets and haptics.
2. **Component inventory → `components.md`.** One entry per shared component in `proto.css` / `proto.js`: rows, groups, fields, pills, tabs, Telegram folder tabs, sheets, Revolut pop-ups, the glass close button, toasts, the dock, the mini player and the island. Each lists variants, states (normal, pressed, disabled, loading, error) and capsule geometry.
3. **Page specs → one file per page.** For each of the ~210 registered pages: every state; navigation entry and exit (push, zoom, sheet, pop); every tap target and its result; the haptic name; zh and en strings. The page registry (`Proto.page({ id, states, … })` in `prototype-source/pages/**`) makes this a script, not manual work.
4. **Reference renders.** Screenshot every page × state × language at iPhone 17 size (402 × 874 pt) using the prototype's tour mode (`test.html?phone&tour=<page-id>:<state>`, `&lang=en`). These are the visual ground truth for Step 4.
5. **Strings → String Catalog.** Convert the zh source strings and `prototype-source/i18n.js` English into `Localizable.xcstrings`, keyed by meaning, not by Chinese text.
6. **Freeze.** Tag the prototype commit used (current: `proto-v35`, branch `proto/player-html`). Design changes after this go into the spec files first, never straight into Swift.

## Step 2 — Build the design system first

Screens go fast and stay clean only if every value comes from one Swift design-system package; no screen file may contain a raw number, colour or animation.

| HTML source | SwiftUI target | Notes |
| --- | --- | --- |
| `--fs-*` type scale | `Font.chein(.body)` etc., SF Pro with Dynamic Type `relativeTo:` | text scales |
| `--r-*`, sheet 38 | `Radius` enum; `RoundedRectangle(cornerRadius:style: .continuous)` | continuous corners |
| spacing tokens | `Spacing` enum (side 16, gap 16, section 30, row 62, field 58, cta 52) | via view modifiers, not literals |
| colours | Asset-catalog colours + `Color.chein.*` | white primary, grey secondary, blue accent only |
| glass levels (20 / 30 / 6) | `.glassEffect()` (iOS 26), `#1C1C1E` fallback | Reduce Transparency handled by the system |
| `P.spring` presets | `Animation.chein.press / glass / sheet / pop / push` = `.spring(response:dampingFraction:)` | same numbers, so motion matches |
| `P.haptic(name)` | `.sensoryFeedback(.selection / .impact(weight:) / .success …)` | one-to-one with the seven names |
| capsule geometry | `CapsuleLabel(icon:text:height:)` computing insets (H − I)/2 and + 0.22 H | every pill uses it |
| components | `CheinButton`, `CheinRow`, `CheinField`, `FolderTabs`, `RevolutCard`, `GlassClose`, `Toast`, `Dock`, `MiniPlayer` | each with a `#Preview` of every state |

Build order: tokens → motion and haptics → primitives (button, row, field, close) → containers (group, sheet, pop-up card) → navigation (dock, large title, scroll edge) → signature moments (seal, fog, lens, 3D card). Check each component against its HTML render before any screen uses it.

## Step 3 — Build screens from the spec

1. **Order:** the 7 roots → pages one tap away → sheets and pop-ups → first run → games and signature moments → long-tail pages. Each wave ships behind a feature flag so the app always runs.
2. **One page per pass:** read its spec and reference renders, write the view only from design-system components, wire navigation through the router, add every state as a `#Preview`.
3. **Navigation:** one `NavigationStack` per tab with a typed route enum mirroring page ids; card-to-page uses `.navigationTransition(.zoom(sourceID:in:))`; sheets use `.presentationDetents`; centred pop-ups are a shared overlay; the dock is a custom tab bar over a `TabView`.
4. **Data:** view models fed by fixtures matching the prototype's `data.js`, so screenshots compare like for like; real services swap in behind the same protocols.
5. **Parallel work:** pages are independent once the design system exists; several developers or agents can each take a lane of page specs.
6. **Done means:** all states previewed, snapshot diff passes, interaction checklist ticked, zh and en both render.

## Step 4 — Verify 1:1

- **Snapshot diff:** render each preview at 402 × 874 pt (same fixtures, same language) and compare to the reference image. Pass: ≤ 1 % of pixels differ outside photos and live data; layout boxes within 1 pt.
- **Layout probe:** compare measured frames (title baseline, row heights, card insets) with spec numbers — catches 1–2 pt drift pixel diffs miss on dark backgrounds.
- **Motion:** record at 60 fps for push, back swipe, sheet, pop-up and lens; compare with `motion-study/SPEC.md` (duration within 10 %, overshoot within 1 %).
- **Interactions:** every tap target ≥ 44 pt and does what the spec says; pressed state within one frame; haptic fires; undo for destructive actions; edge swipe and sheet drag follow the finger.
- **Accessibility:** Accessibility Inspector, Dynamic Type to AX5, VoiceOver in zh and en, Reduce Motion and Reduce Transparency.
- **Gate:** a page merges only when all five pass.

## Clean code rules

The HTML is the spec, never the source: its late style patches, overrides and `!important` rules exist only to fix the prototype and are not ported.

- **Layers:** `CheinDesign` package → `Features/<Area>/<Page>View.swift` + `<Page>Model.swift` → `App` (router, tabs, dependency container). Features never import each other.
- **No literals in features:** fonts, colours, radii, spacing, durations and haptics only from `CheinDesign`; a lint script fails the build on raw numbers in `Features/`.
- **One component per concept:** variants are parameters, never copies.
- **State:** `@Observable` view models; side effects (network, location, haptics) behind protocols.
- **Names follow the spec:** `club-detail` → `ClubDetailView`.
- **Strings:** only through the String Catalog; no Chinese literals in Swift.
- **Previews are the catalogue** and the snapshot-test inputs.
- **Not ported:** Safari hacks (iframe embeds, zoom fitting, tour mode, review panel), duplicated page ids, per-lane CSS prefixes.

## Pitfalls — what does not translate directly

| In the HTML | Native reality | Do this |
| --- | --- | --- |
| `backdrop-filter` blur levels | Liquid Glass; blur radius not exposed | `.glassEffect`, compare by screenshot |
| `border-radius` | circular corners | `.continuous` corners |
| CSS `linear()` spring curves | real springs with velocity | use the `P.spring` numbers directly |
| simulated scroll edge, large title, swipe back, sheet detents | built into SwiftUI / UIKit | use the system versions |
| Dynamic Island demo | ActivityKit Live Activity | design within compact / minimal / expanded |
| Widgets gallery | WidgetKit + App Intents | gallery is the visual spec only |
| haptic cues | Taptic Engine | `.sensoryFeedback` with the seven names |
| embedded HTML games (`games/`) | native modules or a `WKWebView` bridge | decide per game |
| pixel text sizes | Dynamic Type | map sizes to text styles |
| hover and mouse drag | touch only | drop hover; keep 44 pt targets |

Rule of thumb: when the system already provides a behaviour the prototype imitated, use the system one and verify it looks the same.
