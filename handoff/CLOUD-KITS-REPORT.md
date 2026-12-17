# Kits lane report (2026-12-17): kit-derived motion components in CheinDesign

Branch `cloud/kits` → draft PR into `swift/cheinui-only`. Brief: `handoff/CLOUD-KITS.md`; rules: `handoff/APPLE-FEEL-REVIEW.md`.

**Additive only.** Seven new files in `CheinUI/Sources/CheinDesign/`; no token value, public signature or behaviour
changed. One private rename: the file-private `CheinPressStyle` used inside `CheinButton` (CheinComponents.swift) is now
`CheinButtonPressStyle`, so it doesn't clash with the new public `CheinPressStyle` (same values, same behaviour).
No lane is migrated in this PR.

Common to all components: Reduce Motion is read and handled; haptics go through `.cheinHaptic`; every component has
`#Preview`s for its states; no UIKit, iOS 17 APIs only (the package's floor).

## 0. `CheinSpring` + `cheinRubberBand` (shared helper, `CheinKitSpring.swift`)
- `CheinSpring(response:damping:)`, presets `.sheet` / `.pop` / `.glass` / `.swipeBackCancel` (same pairs as `CheinMotion`).
- `spring.animation(distance:velocity:)` → an `Animation` that starts at a drag's release velocity (pt/s); use this to
  fix Apple-feel finding 2 in lanes: `withAnimation(CheinSpring.sheet.animation(distance: target - offset, velocity: value.velocity.height)) { offset = target }`.
- `spring.value(from:to:velocity:time:)` closed-form position; `settleDuration`.
- `cheinRubberBand(_ overshoot:dimension:)` → resistance past an end.

## 1. `CheinPressStyle` (`CheinPressStyle.swift`)
- `public struct CheinPressStyle: ButtonStyle` — `init(_ variant: .row | .card | .pill, haptic: Bool? = nil)`.
- Shorthands: `.buttonStyle(.cheinRow)` (dim 0.55), `.cheinCard` (0.97 scale), `.cheinPill` (0.96 + `.light` on touch-down).
- Reacts on touch-down (`isPressed`, `CheinMotion.press`), springs back with `CheinMotion.pop`; disabled buttons don't react.
  Reduce Motion keeps the dim, drops the scale.
- Previews: row list, card, pill + disabled pill.
- **Adopt:** (1) turn the row/card's `onTapGesture { … }` into `Button(action: …) { label }`;
  (2) add `.buttonStyle(.cheinRow / .cheinCard / .cheinPill)`; (3) delete the hand-made `isPressed` state / scale
  and any `.cheinHaptic(.light, trigger: taps)` that the pill variant now plays.

## 2. `CheinResultHaptic` / `.cheinResultHaptic(result:)` (`CheinResultHaptic.swift`)
- `public enum CheinResultHaptic { success, warning, error }` (`.haptic` → `CheinHaptic`).
- `.cheinResultHaptic(result: CheinResultHaptic?)` — fires when the value changes to non-nil; nil = idle / loading.
- `.cheinResultHaptic(result: someEquatable) { value in … ? .success : nil }` — maps a lane's own load / submit state.
- Never fires on the tap; the same outcome twice needs a `nil` (or other) value in between.
- Previews: success, warning, error (each after a simulated 0.8 s save).
- **Adopt:** (1) find `.cheinHaptic(.success|.warning|.error, trigger: taps/successTaps/…)` (finding 1 list);
  (2) change the tap's haptic to `.selection` / `.light`, set a `CheinResultHaptic?` state to `nil` on tap and to the
  outcome when the async call returns; (3) add `.cheinResultHaptic(result: state)` and drop the old trigger.

## 3. `CheinSnapDrag` / `.cheinSnapDrag(...)` (`CheinSnapDrag.swift`)
- `.cheinSnapDrag(stops: [CGFloat], selection: Binding<Int>, axis: .vertical|.horizontal = .vertical,
  landing: .selection|.rigid = .rigid, zone: 16, spring: CheinSpring = .sheet, dismissDistance: 90, onDismiss: (() -> Void)? = nil)`.
- Stops are offsets along the axis (sorted; larger = further down/right). 1:1 follow, rubber band past the ends
  (free past the last stop when `onDismiss` is set), target = stop nearest the projected end
  (`predictedEndTranslation`), so a flick skips stops; a flick past the last stop by `dismissDistance` calls `onDismiss`.
- Settle: closed-form `CheinSpring` driven by a `TimelineView`, starting at the release velocity; a new touch mid-settle
  takes over from the on-screen position (interruptible); external `selection` changes settle there.
- Haptic: exactly one `.selection` / `.rigid` when a stop's zone is entered (while dragging, or at the moment the settle
  reaches the zone). System-cancelled drags settle back. VoiceOver: adjustable action steps through stops.
  Reduce Motion: jumps to the chosen stop, haptic still once.
- Previews: drawer half, drawer open, flick-to-dismiss drawer, 5-stop horizontal slider (`.selection`, `.pop`).
- **Adopt:** (1) in the 26 drag files of finding 2 that end in a snap, remove the hand-written `DragGesture` + offset
  state; (2) add `.cheinSnapDrag(stops:selection:…)` with the page's stop offsets bound to its existing index state;
  (3) for dismissible sheets pass `onDismiss`, for small stops pass `landing: .selection`.

## 4. `CheinToastStack` + `CheinToast` (`CheinToastStack.swift`)
- `CheinToast(title:message:kind: .info|.success|.warning|.error, duration: 4)`;
  `CheinToastStack(toasts: Binding<[CheinToast]>, edge: .top|.bottom = .top, visibleCount: 3)`; append = show (last = newest).
- Newest in front; older toasts scale (−5 % per level) and peek 10 pt behind; swipe toward the edge or sideways to
  dismiss (projected end + release velocity), rubber band away from the edge; timers pause while touched and while
  VoiceOver runs; result haptic only when a `.success/.warning/.error` toast appears (info is silent).
  Reduce Motion: fades instead of slides.
- Previews: empty (with buttons), stacked ×3, bottom edge.
- **Adopt:** (1) replace the lane's own banner/toast state with `@State var toasts: [CheinToast] = []`;
  (2) `.overlay(alignment: .top) { CheinToastStack(toasts: $toasts) }` at the page root;
  (3) append `.success`/`.error` toasts only from the async result (and drop the tap-time success haptic).

## 5. `CheinSegmentedTabs` + `CheinSegmentedTab` (`CheinSegmentedTabs.swift`)
- `CheinSegmentedTabs(_ tabs: [CheinSegmentedTab<ID>], selection: Binding<ID>, allID: ID? = nil)`;
  `CheinSegmentedTab(id:title:systemImage:)`.
- Only the selected tab shows its label (others icon-only, title = VoiceOver label, `.isSelected` trait); the pill
  moves with `CheinMotion.glass` via `matchedGeometryEffect`; `.selection` haptic on change; tapping the selected tab
  again switches to `allID` (if `allID` isn't one of the tabs, no pill shows = "all"). Reduce Motion: short fade.
- Previews: primary selected, "all" (none highlighted), last selected.
- **Adopt:** (1) map the lane's filter enum to `[CheinSegmentedTab<Filter>]` with SF Symbols;
  (2) replace the hand-made chip row with `CheinSegmentedTabs(tabs, selection: $filter, allID: .all)`;
  (3) delete the row's own `.cheinHaptic(.selection, trigger: …)` (the component plays it).

## 6. `CheinLiquidHeader` (`CheinLiquidHeader.swift`)
- `CheinLiquidHeader(title:subtitle:collapseDistance: 52) { trailing } content: { … }` and a no-trailing init.
- Owns the `ScrollView`; a geometry probe reads the scroll position (iOS 17 safe, no `onScrollGeometryChange`);
  the large title shrinks (to 0.82) / fades over `collapseDistance` while the inline title + material bar fade in;
  pull-down past the top grows the large title slightly and it returns on release. Reversible, no scroll-jacking.
  Reduce Motion: crossfade only.
- Previews: long list, short list, no trailing.
- **Adopt:** (1) replace a page's `ScrollView { title; rows }` + custom sticky bar with `CheinLiquidHeader(title:) { trailing } content: { rows }`;
  (2) move bar buttons into `trailing`; (3) remove the page's own offset-reading / title-fading code.

## Compile
compile: pending — the PR #483 check (run 50129909129) was queued, then cancelled within the 20-minute window; the code has not been compiled yet (no Swift toolchain on Linux).
