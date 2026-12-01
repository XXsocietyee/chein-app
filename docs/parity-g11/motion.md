# G11-motion: one motion system

Branch `parity/g11-motion`, from `origin/parity/g11-ds` (`74c868fba`). Spec: `docs/design-ref/DESIGN-MOTION-SPEC.md` §6 (on `parity/g1-briefs`). Reference: `docs/design-ref/game-proto/look.js`, `page.css`, `docs/design-ref/refs-1201*/`.

Nothing here was compiled: there is no macOS or Xcode in this container and no CI workflow triggers on this branch. See §7.

## 1. Tokens (§6.2) — `App/DesignSystem/CYMotion.swift`

Pages use only these. `CYMotion.Token` is the same set as values, so a component can take "which token" as a parameter.

| Token | SwiftUI | Use | Reduce Motion fallback (carried by the token) |
|---|---|---|---|
| `CYMotion.press` | `.spring(duration: 0.2, bounce: 0)` | touch-down, toggle, small indicator | linear 0.10 s (dim, no scale) |
| `CYMotion.snappy` | `.snappy(duration: 0.26, extraBounce: 0.04)` | icon swap, selection highlight | ease-out 0.15 s cross-fade |
| `CYMotion.smooth` | `.smooth(duration: 0.35)` | panel, height, progress, layout move, number landing | `fade` (0.20 s) |
| `CYMotion.morph` | `.spring(duration: 0.42, bounce: 0.12)` | shared element, shape change | `fade` |
| `CYMotion.enter` | `.timingCurve(0.16, 1, 0.3, 1, duration: 0.3)` | something arrives | `fade` |
| `CYMotion.exit` | `.timingCurve(0.7, 0, 0.84, 0, duration: 0.18)` | something leaves | ease-out 0.15 s |
| `CYMotion.celebrate` | `.spring(duration: 0.5, bounce: 0.35)` | celebration only | `fade` |
| `CYMotion.Stagger.item` / `itemDelay(i)` | 0.035 s per item, capped at 0.40 s | list entrance | no delay |
| `CYMotion.Stagger.char` / `charDelay(i)` | 0.016 s per character | story title | no delay |
| `CYMotion.Scale.press` / `.modal` | 0.97 / 0.96 | press, centred modal | no scale |
| `CYMotion.Blur.subtle` / `.soft` / `.text` | 2 / 4 / 8 | content cross-switch | no blur |
| `CYMotion.Distance.micro` / `.base` / `.medium` | 4 / 8 / 12 | text swap, page slide, text rise | no travel |

How a page asks for a token with its fallback:

| Call | What it does |
|---|---|
| `.cyMotion(.smooth, value: x)` | `.animation` with the token; reads Reduce Motion itself |
| `.cyMotion(.enter, delay: CYMotion.Delay.beat, value: x)` | the same, delayed from its cause |
| `CYMotion.animate(.enter, reduceMotion: rm) { … }` | `withAnimation` with the token or its fallback |
| `CYMotion.token(.morph, reduceMotion: rm)` | the `Animation` value (token or fallback) |
| `AnyTransition.cyEnter(distance:reduceMotion:)`, `.cyModal(reduceMotion:)` | enter / exit transitions that drop travel and scale under Reduce Motion |

Named helpers for what the seven curves do not cover (opacity only, live values, loops, caller-owned times):

| Name | Value | Use |
|---|---|---|
| `fade` | ease-in-out 0.20 s | opacity or colour only; also the general fallback |
| `track` / `clock` | linear 0.16 s / 0.05 s | a value following a sensor / a per-frame timer ring |
| `second` | linear 1 s | once-per-second countdown bar |
| `reveal`, `revealOver(s)` | smooth 1 s / caller time | count-up, score, drawn route |
| `breathe`, `breathe(index:)`, `pulse`, `shimmer` | loops | live state only; never started under Reduce Motion |
| `sweep` | ease-in-out 0.45 s | one pass of a light (edge glow comet) |
| `progress(s)`, `settle(s)`, `accelerate(s)` | linear / decelerating / accelerating over a caller time | hold ring, wheel or dice, first half of a flip |
| `handoff(relativeVelocity:)` | interpolating spring, stiffness 300, damping 26 | drag release with velocity |
| `CYMotion.Duration.*`, `CYMotion.Delay.*` | named seconds | every duration and delay a page needs |

Old names (deprecated, still compile):

| Old | Now | Old | Now |
|---|---|---|---|
| `CYMotion.release` | `snappy` | `CYMotion.seal` | `celebrate` |
| `CYMotion.standard` | `smooth` | `CYMotion.hero` | `morph` |
| `CYMotion.entrance` | `enter` | `CYMotion.numericRoll` | `smooth` |
| `CYMotion.sheet` | `smooth` | `CYMotion.hide` | `exit` |
| `CYMotion.moment` | `morph` | `CYMotion.reduced` | `fade` |

`CYMotion.press` keeps its name with the spec value (was response 0.12 / damping 0.9). All 192 uses of the old names in `App/` and `Tests/` were renamed, so the deprecation attribute produces no warning on this tree except in `R3PlayerMotionTests`, which checks the aliases on purpose.

Second token sets, now names over the one set (so their callers compile):

| Set | Before | After |
|---|---|---|
| `MotionR2.spring` / `.press` (`App/NativeR2/Motion`) | own springs | `morph` / `celebrate` |
| `NativeR2RollingNumber`, sheet backdrop, route replay, metrics, rewards, edge glow | `.smooth`, `.easeOut(…)`, `.easeInOut(…)` | `smooth`, `reveal`, `enter`, `exit`, `breathe` |
| `EditorKitMotion.*` (`EditorKitFoundation.swift`) | `EditorMotionSpec` seconds and springs | `enter`, `smooth`, `press` with the token fallback |
| `EditorDragReorderMotion.settle` | own interpolating spring | `CYMotion.handoff` |
| `QuestifyMotion.press` / `.release` / `.content` | own curves | `press` / `snappy` / `fade` |
| `ClubR1Motion` | own spring and fade | `smooth`, `exit` |
| `IslandOverlay.spring` | own spring | `morph` |
| `CYDS.Motion.enter` / `.exit` | ease-out / ease-in over the given seconds | `enter` / `exit` (the seconds argument is kept, not used) |
| `CityTokens.*Spring` | old `CYMotion` names | new `CYMotion` names |

## 2. Catalogue (§6.3)

One implementation each, in `App/DesignSystem`. "New" means added by this lane; "existing" means it was already there and now runs on the tokens.

| Pattern | API | Native API used | Token | Reduce Motion | State |
|---|---|---|---|---|---|
| Submit morph (label → spinner → ✓) | `CYSubmitButton(_:doneTitle:phase:)`, `CYSubmitPhase` | one `Button` drawn by `CYDSButtonStyle`; `symbolEffect(.bounce)`; blur-swap transition | press → smooth | the three states cross-fade | new |
| | `CYMorphButton`, `CYResultButton` | — | smooth | cross-fade | existing (club join, in-place result) |
| Error shake | `.cyErrorShake(trigger:)` | `keyframeAnimator` (8 / 6 / 4 pt) + error haptic | keyframes | no movement, haptic stays | new |
| Success check | `CYSuccessCheck`, `.cySuccessBounce(trigger:)` | `symbolEffect(.bounce)` + success haptic | — | still symbol, haptic stays | new |
| Numeric roll | `.cyNumericRoll(_:)`, `.cyMilestoneRoll(_:)` | `contentTransition(.numericText(value:))`, `monospacedDigit` | smooth; milestone celebrate | digits cross-fade | existing / new (milestone) |
| Text state swap | `CYTextSwap(value:label:)`, `.cyTextSwap(value:)` | `AnyTransition.modifier` (4 pt travel, 2 pt blur); `contentTransition(.interpolate)` | snappy | cross-fade | new |
| Icon swap | `.cyIconSwap(value:)` | `contentTransition(.symbolEffect(.replace))` | snappy | cross-fade | new |
| Skeleton → content | `CYContentSwap` | `AnyTransition.cyBlurSwap(distance: 0)` (2 pt cross-blur) | smooth | instant | existing, was a plain cross-fade |
| Shimmer text | `.cyShimmer(active:)` | `LinearGradient` masked by the label, linear loop | `shimmer` (linear) | plain text | new |
| Toast from the island, with undo | `.cyToast(message:tone:undoTitle:duration:onUndo:)` | overlay at the top; `AnyTransition.cyIsland` (grows from the top) | enter / exit | fade | existing, moved from the bottom edge to the island area |
| Edge glow | `.cyEdgeGlow(trigger:color:)`, `.cyEdgeGlow(trigger:look:)` | `Animatable` stroke + haptic ladder | `sweep`, enter | solid ring, one haptic | existing; look colour overload new |
| 3D badge drag-flip | `CYFlipBadge(front:back:)` | `rotation3DEffect`, `DragGesture` with predicted end, moving highlight | gesture; settle on morph | no turning; swipe cross-fades | new |
| Spoiler dust | `.cySpoiler(revealed:hint:)` | `TimelineView` + `Canvas` particles over blurred content | smooth | still dust, cross-fade | new |
| Pin → card pop-out | `.cyPinPopOut(item:anchor:alignment:card:)`, `AnyTransition.cyPopOut(from:)` | scale from the pin's anchor | morph in, exit out | fade | new |
| Checklist progress ring | `CYChecklistRing(done:total:)`, `CYChecklistTitle` | `Circle().trim` arcs, one per item; ✓ when complete | smooth | arcs cross-fade | new (`CYStepChecklist` in `App/NativeR2/Components` is unchanged apart from its curves) |
| Avatar-group lift | `CYAvatarGroup(items:lifted:avatar:)` | overlap stack; lifted tile rises, tilts, comes to front | morph; arrivals enter | no rise or tilt | new |
| Card → detail | `.cyHeroSource`, `.cyHeroDestination` | `matchedTransitionSource`, `navigationTransition(.zoom)` | system | plain push | existing |
| Press | `CYPressableStyle`, `.cyPressEffect` | `ButtonStyle` | press (down and up) | dim | existing |
| List entrance | `.cyStaggeredAppear(index:gate:)` | — | enter + `Stagger.item` | appears at once | existing, was 50 ms per item |

Not built here (they need a page, a v2 design-system piece, or iOS 26 glass, and the brief says no new pages):

| Row of §6.3 | Why |
|---|---|
| Tab bar avatar expansion (`GlassEffectContainer` + `glassEffectID`) | belongs to the design-system v2 tab bar on `parity/g11-ds` |
| Filter / segment sliding highlight | `CYSegmented` and `CYChipRow` are ds-core files; the `snappy` token is there for them |
| Roam fog radial reveal, wallet stack, now-playing morph, gesture onboarding, offline illustration | page work for the screen lanes; the tokens and transitions they need exist |
| Numeric wheel for milestones | `cyMilestoneRoll` uses `numericText` on `celebrate`; no separate wheel view |

## 3. Theme motion signatures (§6.4) — `App/DesignSystem/CYThemeMotion.swift`

| Look | Chapter transition | Story text (title / options / body pool) | Pop-up entry |
|---|---|---|---|
| STARDUST | `IRIS`: circle closes, then opens | gather / rise / gather, rise, glow | glass grows from the centre, blur 8 → 0 |
| PAPER | `PAGE`: turns in around the trailing edge, away around the leading edge | ink / drop / type, ink, drop | paper slides up with a 2.5° turn and settles flat |
| SURVIVAL | `GUST`: a tilted panel blows in from the leading side and out on the trailing side | wind / signal / wind, signal, fog, drop | plate slides in from the edge, one rigid tap when it lands |
| CYBER | `SURGE`: the panel flashes in while a bolt line runs down | neon / scan / decode, neon, scan, wipe | the cut panel scans open from the top |

| Piece | API | Timing | Reduce Motion |
|---|---|---|---|
| Transition driver | `CYThemeMotion.run(fromCovered:reduceMotion:apply:)`, drawn by `CYLookTransition(kind:coverage:uncovering:)` | cover 0.46 s cubic (0.6, 0, 0.3, 1), swap at 0.52 s, uncover 0.56 s cubic (0.4, 0, 0.2, 1) — `page.css` `.lt` | 0.2 s cross-fade layer (`FADE`) |
| Text | `CYThemeText(_:look:role:paragraph:)`, `CYThemeMotion.effect(for:role:paragraph:)` | per-effect times from `page.css` `.fx-*` | text is simply there |
| Pop-up | `.cyThemePopEntry()` (applied inside `cyModal`) | 0.36 s, `popIn` | panel fades in |

`ChapterStoryView` now calls the driver instead of its own 140 / 170 ms pair. A route that names its own transition keeps it (`CYThemeLook.transition`, resolved by the mini-program rule in Core); a look built in code takes the signature of its style.

Differences from `look.js` that are still open:

| Item | Now | Prototype |
|---|---|---|
| Story text | the line moves as one piece; `type` and `decode` change character by character | every character has its own offset and delay (needs `TextRenderer`, iOS 18) |
| `CYThemeText` in the reader | available, not yet used by `ChapterStoryView` paragraphs (they keep `ChapterReadingReveal`) | all story lines use it |
| PAPER pop-up | slide + turn, no corner curl | corner curl on landing |
| Chapter swap | the new chapter is already under the cover while it closes (the reader swaps on `chapterID`) | content swaps at 520 ms, fully covered |

## 4. Haptics (§6.5) — `App/DesignSystem/CYHapticMoments.swift`

| Moment | Helper | `.sensoryFeedback` | Route |
|---|---|---|---|
| select, switch | `CYHaptic.select()`, `.cyFeedback(.select, trigger:)` | `.selection` | `HapticsService` |
| primary button down | `CYHaptic.primaryPress()` | `.impact(weight: .light)` | `HapticsService` |
| success, arrival, done | `CYHaptic.success()` | `.success` | `HapticsService` |
| wrong, failed | `CYHaptic.error()` | `.error` | `HapticsService` |
| warning | `CYHaptic.warning()` | `.warning` | `HapticsService` |
| drag snap | `.cyFeedback(.snap, trigger:)` | `.alignment` | system feedback, gated by the in-app switch |
| slider notch | `.cyFeedback(.step, trigger:)` | `.increase` | system feedback, gated by the in-app switch |
| medal lands | `CYHaptic.medalDrop()` | `.impact(weight: .heavy)` | `HapticsService` |

`CYHaptics` (the older eight-case map) is unchanged and is what the moments resolve to.

## 5. Ad-hoc animations, before and after

Counted by `tools/check_design_lint.py` part 3 (`raw animation curve`: `.spring(`, `.easeOut(`, `.easeIn(`, `.easeInOut(`, `.linear(`, `.snappy(`, `.smooth(`, `.bouncy(`, `.timingCurve(`, `.interactiveSpring(`, `.interpolatingSpring(`, a bare system curve, or `withAnimation { }`; `raw animation duration`: `duration:` / `withDuration:` / `response:` / `.delay(` with a number).

| | Before (`74c868fba`) | After |
|---|---|---|
| Raw curves outside `App/DesignSystem` | 175 in 100 files | 0 |
| Raw durations outside `App/DesignSystem` | 147 | 4 in 1 file |
| Distinct literal durations outside `App/DesignSystem` | 43 | 3 |
| Raw curves inside `App/DesignSystem` | 138 in 40 files | 41 in 18 files |
| Raw durations inside `App/DesignSystem` | 125 | 27 |
| Files that use `CYMotion` | 83 of 217 animated files | 176 of 219 |

Each site was mapped by what it animates, not by its number. Examples: a bouncy spring on a progress ring became `smooth` (progress must not overshoot); the same spring on a stamp landing became `celebrate`; `easeOut 0.25` became `enter` where a cue appears and `exit` where it leaves.

What is left:

| Where | What | Why |
|---|---|---|
| `App/PlayKitSpatialRevealView.swift` (4 durations) | `SCNAction` drop / rise / settle / grow | SceneKit physics, not SwiftUI animation; in the baseline |
| `App/DesignSystem` (41 curves) | the token definitions themselves, theme transition curves, keyframe tracks, and 12 component-specific motions (album sheen and finite pulse, dice tumble, onboarding stamp beat, pass border spin, purchase spinner, failure shake ×2, foil sheen ×2, tab label cross-over and edge track) | each is one component's own motion; the design system may hold literals |

Timing changes a person should look at on a device (the token is shorter or longer than the old literal):

| Site | Old | New |
|---|---|---|
| Chapter transition (`ChapterStoryView`) | 0.14 s cover, 0.17 s uncover | 0.46 s / 0.56 s (look.js) |
| Toast position | bottom edge | top, island area |
| `AICharacterPresence` breathing | 1.2 s half-cycle | 2.4 s (`breathe`) |
| Wrong-answer flash (`NativeGameShell`, `CYPlayVerdict`) | 0.42–0.6 s decay | `exit` / `fade` (0.18–0.2 s) |
| Onboarding window arrivals (`CYOnboardingLight`) | 0.7 s | `enter` (0.3 s) |
| Reaction game "go" colour (`NativeGameTimedKit`) | linear 0.12 s | `fade` 0.2 s |
| `PlayInPlayTools` ritual ring | 0.6 s | `smooth` 0.35 s |
| List stagger (`cyStaggeredAppear`, `CYSignature`) | 50 / 80 ms per item | 35 ms, capped at 0.4 s |
| `OBMotion.tilt` | interactive spring | `track` (linear 0.16 s) |
| Motion lab fixture auto-scroll | 2.2 / 1.6 s | `reveal` 1 s |

## 6. Lint

`tools/check_design_lint.py` has a third part with its own baseline, `tools/motion_lint_baseline.json` (a separate file so screen lanes that lower `design_lint_baseline.json` do not conflict with it).

| Kind | Fails on | Baseline now |
|---|---|---|
| raw animation curve | any new raw curve outside `App/DesignSystem` (and `App/Theme`) | 0 |
| raw animation duration | any new numeric `duration:` / `withDuration:` / `response:` / `.delay(` outside `App/DesignSystem` | 4 (`PlayKitSpatialRevealView.swift`) |

`python3 tools/check_design_lint.py --report-motion App/Roam` lists hits with lines; `--update` lowers the baseline, never raises it.

