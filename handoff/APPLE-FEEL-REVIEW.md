# Apple-feel review: haptics, animation pacing, snap (2026-12-17)

Owner: "Review our UI against these Apple guidelines — the subtle haptic feedback, the pacing of animations, and the
magnetic (snap-to) effects." References: Apple HIG (Playing haptics, Feedback), WWDC18 "Designing Fluid Interfaces",
WWDC21 "Practice audio haptic design", Emil Kowalski's `apple-design` skill ("it should feel like an Apple product").
Native code measured in `CheinUI/Sources` at 7a2f01a42.

## What is already right
- **Pacing = springs from tokens.** The six CheinDesign springs match the prototype tokens exactly (glass 0.24/1.0,
  sheet 0.33/1.0, pop 0.36/0.78, push 0.36/0.86, swipe-back finish 0.32/1.0 and cancel 0.36/0.84); ~2,460 animation
  sites use `CheinMotion`, only 9 hand-written curves (all loops: shimmer, confetti fall, bobbing hint) remain.
- **Haptics are system ones** (`sensoryFeedback`: selection, impact light/medium/rigid/heavy, success/warning/error),
  no haptic stacked on a `Toggle`/system control, none fired from scroll position.
- **Snap uses the native machinery** where it exists: 29 `scrollTargetBehavior(.viewAligned)` + 2 `.paging`
  carousels (native velocity-aware snapping), 24 `presentationDetents` sheets.
- **Reduce Motion** is read in all 20 lanes.

## Findings to fix
1. **Notification haptics on taps (HIG: "only for the outcome of a multi-step process").** 95 `.success`,
   46 `.warning`, 9 `.error` call sites; many are bound to a button-tap counter (`trigger: taps` ×18, `successTaps`,
   `picks`, `tabTaps` …), e.g. `L10Teams/Support.swift:1282`, `L17Topics/Chrome.swift:940`,
   `L17Topics/Sheets.swift:768`, `L20Play/Explore.swift:1417` — the success buzz fires the instant the button is
   pressed, before anything succeeded. Rule: press = `.selection` (choices, tabs, toggles of custom controls) or
   `.light` impact (buttons that commit something small); `.success` / `.warning` / `.error` only when the async
   result arrives (saved, paid, joined, arrived, failed). `.medium`/`.rigid` = a view snapping into place (detent,
   card landing); `.heavy` = rare, large thing locking in.
2. **Drags without velocity handoff (WWDC18: "velocity is state").** 80 files use `DragGesture`, 54 read velocity or
   `predictedEndTranslation`; 26 do not (L01 Template/Onboarding/Session/RootMine, L02 MapCity/Search,
   L03 Seal, L04 CityStampPage, L05 AlbumBadges, L06 ChannelAdmin/Catalog/Components/ChatView, L10 Catalog/Support,
   L11 Sheets, L13 Screen, L16 BadgesPage, L15 CropScreen, L17 TemplatesFidFlip, …). For each drag that ends in a
   settle (dismiss, snap back, page, flip, swipe action): decide by projected end position
   (`value.predictedEndTranslation`), not by distance alone, and start the settle spring with the gesture's velocity
   (`.interpolatingSpring(…, initialVelocity:)` or `withAnimation(.spring(response:dampingFraction:blendDuration:))`
   + `Transaction` velocity). A fast flick must be able to dismiss / skip past the nearest target.
3. **Magnetic snap points need a haptic tick and a soft edge.** When a custom drag snaps to a target (sheet detent,
   card stack, slider stop, map recenter, seal press), fire one `.selection` (small stops) or `.rigid`/`.medium`
   (a card landing) exactly when it crosses into the snap zone — once, not on every frame — and rubber-band past the
   ends (resistance, not a hard stop).
4. **Press state on touch-down everywhere.** Custom tappable rows/cards must dim/scale on press-down (button style),
   not on tap-up; check every `onTapGesture` that isn't inside a `Button` with a press style.
5. **Interruptible.** Animations must not block input: no `.disabled(isAnimating)` style gates; a new touch during a
   settle takes over from the current position.

## Prototype (HTML) side
The HTML already models this (`P.spring` with velocity, haptic cue names under the phone). Apply the same haptic
grammar to the `P.haptic(...)` calls where a page fires `success` on a plain tap.

## Component kits to learn from (owner: "many components we can learn from, such as various kits")
Use as references for structure and motion, not to copy visuals:
- Apple Design Resources — iOS 26 UI Kit (Figma/Sketch), SF Symbols 7 (symbol effects for state changes).
- Apple sample code: "Building a great Mac app with SwiftUI", "Backyard Birds", "Destination Video" (navigation, sheets).
- Emil Kowalski's skills (`apple-design`, `gestures`, `choreograph`) and his web kits Vaul (drawer with velocity
  snap points) and Sonner (toast stacking) — the motion rules port directly to SwiftUI.
- Family (wallet app) and Linear iOS motion studies — sheet height that follows content, press physics.
Pull concrete components from these into CheinDesign only through the owner (CheinDesign is frozen).
