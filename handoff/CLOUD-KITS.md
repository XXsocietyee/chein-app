# Kits lane (2026-12-17): kit-derived motion components in CheinDesign

The owner approved adding components learned from UI kits into `CheinUI/Sources/CheinDesign` ("OK for kits too").
ADDITIVE ONLY: new files / new types; do not change any existing token value, component signature or behaviour
(other lanes depend on them). Read `handoff/APPLE-FEEL-REVIEW.md` first (the rules these components encode).

Branch `cloud/kits` from `origin/swift/cheinui-only`; draft PR into `swift/cheinui-only`; compile via the PR's
"CheinUI compile check" (wait at most 20 min total, then write "compile: pending"). Every component gets `#Preview`s
for its states and honours Reduce Motion; haptics use `CheinHaptic` / `.cheinHaptic`.

## Components
1. `CheinPressStyle` (ButtonStyle) — press-down scale/dim on touch-down (not tap-up), spring back with `CheinMotion`,
   optional `.light` impact on press; variants: row (dim), card (0.97 scale), pill (0.96 + light haptic).
2. `CheinResultHaptic` helper — `.cheinResultHaptic(result:)` that fires `.success` / `.warning` / `.error` only when
   an async result value changes (never on the tap), so lanes can replace `trigger: taps` success buzzes.
3. `CheinSnapDrag` (ViewModifier) — Vaul-style draggable with snap points: follows the finger 1:1, rubber-bands past
   the ends, on release chooses the target by projected end (`predictedEndTranslation`) so a fast flick skips ahead
   / dismisses, settles with a spring that starts at the release velocity, fires ONE `.selection` (small stops) or
   `.rigid` (card landing) when entering a snap zone; interruptible (a new touch takes over mid-settle).
4. `CheinToastStack` — Sonner-style stacked toasts: newest on top, older ones scale/offset behind, swipe up/side to
   dismiss with velocity, auto-dismiss timer paused while touched, `.success`/`.error` haptic only for result toasts.
5. `CheinSegmentedTabs` — mail-style tabs: only the selected tab shows its label, the others shrink to icons; the
   indicator moves with a spring (matched geometry); `.selection` haptic on change; tapping the selected tab again
   can switch to "all".
6. `CheinLiquidHeader` — a large header that shrinks / fades into the nav bar as the list scrolls (scroll-geometry
   driven, reversible, no scroll-jacking) and returns on pull-down.
Add a `handoff/CLOUD-KITS-REPORT.md` with each component's API, previews, and a 3-line "how to adopt" per lane.
Do NOT migrate lanes to these components in this PR (a follow-up lane will).
