# Native standard (owner 12-19) — "natively optimized, Apple Design Award level, not HTML in Swift"

Owner: "Nothing about it feels truly natively optimized. Look at Apple Design Award winners and what sets them apart.
Is this really any different from standard HTML?"

## Diagnosis (measured on qa/parity-1219)
The app already calls many system APIs (738 navigationTitle, 317 presentationDetents, 276 sensoryFeedback), but the
screens are hand-laid web layouts: 1,331 ZStack and 396 GeometryReader, 73 fixed `.font(.system(size:))`, custom dark
cards copied from the mini-program, explanatory copy, only 2 Liquid Glass uses, 9 zoom transitions, 0 TipKit, 3 Swift
Charts. It looks like the HTML prototype rendered in SwiftUI.

## What ADA apps do that we don't (Gentler Streak 2024, Crouton 2024, Flighty 2023, Things, Bear)
1. System structure first: large titles that collapse, toolbar items on Liquid Glass, floating tab bar, segmented
   controls, system lists — then brand on top (colour, illustration, one signature element).
2. Content is the interface: big numbers with Dynamic Type text styles (Gentler Streak "1h 15m" tiles), real data in
   Swift Charts, no paragraphs.
3. Motion that explains: card → detail zoom transitions (`.matchedTransitionSource` + `.navigationTransition(.zoom)`),
   symbol effects on state change, spring defaults, interruptible gestures.
4. The app lives outside itself: Live Activity + Dynamic Island while a run is in progress (Flighty), widgets
   (passport, streak), App Intents / Shortcuts, Spotlight.
5. Teaching without text: TipKit popover tips on first use instead of grey explanation lines.
6. Feel: `.sensoryFeedback` on every success/selection/impact, `.contextMenu` with previews on cards, `.swipeActions`
   on rows, `.refreshable`, `.searchable` with scopes/tokens.

## Rules for every SwiftUI screen
- Layout with system containers: `NavigationStack` + `.navigationTitle` (large on roots), `.toolbar`, `List`/`Form`
  (insetGrouped) or `ScrollView` + `LazyVStack` with system spacing. No custom header bars, no fake back buttons,
  no `GeometryReader` for ordinary layout, no ZStack positioning of whole screens.
- Type: text styles only (`.largeTitle`…`.caption2`, `.fontWidth`, `.fontDesign(.rounded)` where branded); no fixed
  sizes; test at AX3 Dynamic Type.
- Materials: iOS 26 Liquid Glass for bars, floating controls and sheets (`.glassEffect`, `GlassEffectContainer`,
  `.buttonStyle(.glass)` / `.glassProminent`); system backgrounds (`.background(.background)`, grouped).
- Colour: semantic colours + one accent; dark/light both first-class.
- Presentation: A–F as system presentations (alert, confirmationDialog, sheet with detents, fullScreenCover, push);
  sheet toolbars carry the × (`ToolbarItem(placement: .cancellationAction)`), never drawn by hand.
- Data viz: Swift Charts (`Chart`, `BarMark`, `SectorMark`, `RuleMark`), `Gauge` for progress, `ProgressView`.
- Maps: SwiftUI `Map` with `Marker`/`Annotation`, `MapCameraPosition`, `.mapStyle(.standard(elevation: .realistic))`,
  `UserAnnotation`, Look Around where useful.
- Live play: ActivityKit Live Activity + Dynamic Island (next stop, distance, timer, team n/4).
- Widgets: passport / streak / next event (WidgetKit, interactive where useful).
- Copy: labels, not explanations; first-use guidance via TipKit.
- Haptics: `.sensoryFeedback(.success/.selection/.impact)` on meaningful events; no sounds.
- Components from the owner's sites (handoff/DESIGN-STANDARD-1219.md §7 on proto/integrated-1218) are used for
  layout/detail/motion, rebuilt with the system controls above.

## Process
Native screens are designed in SwiftUI directly against these rules and the references; the HTML prototype defines
flow and content only, not the visual. Every screen PR includes simulator screenshots (light/dark, zh/en, AX3) and a
short video of its transitions.

## Apple's own wording this standard rests on (HIG, pulled 12-19)
- design-principles › Familiarity: "Ground your experience in established physical and digital patterns and apply them
  consistently throughout your design."
- branding: "Express your brand with familiar components." · "Ensure branding always defers to content." · "Help
  people feel comfortable by using standard patterns consistently … Place UI in expected locations."
- designing-for-ios: "limiting the number of onscreen controls while making secondary details and actions
  discoverable with minimal interaction" · "Adapt seamlessly to appearance changes — like device orientation, Dark Mode,
  and Dynamic Type".
- typography: "Consider using the built-in text styles."
- onboarding: "Teach through interactivity." · "Consider providing a collection of context-specific tips instead of a
  single onboarding flow."
- liquid-glass: "Don't use Liquid Glass in the content layer." · "Use Liquid Glass effects sparingly. Standard system
  components pick up the material automatically."
- live-activities: "A Live Activity lets people track the progress of an activity, event, or task at a glance."
- sheets: "The Cancel (or Close) button dismisses a sheet … In iOS and iPadOS, for sheets with a single view, the
  Cancel button belongs on the leading edge of the top toolbar. When present, the Done button belongs on the trailing
  edge." → use `ToolbarItem(placement: .cancellationAction)` / `.confirmationAction` and let the system place them;
  this supersedes "× top-right" in DESIGN-STANDARD-1219 §3 (the owner's rule is consistency: same place on every sheet).
- Apple Design Awards › Interaction: "intuitive interfaces and effortless controls that are perfectly tailored to their
  platform." 2026 winners to study: Moonlitt (Interaction), Tide Guide (Visuals and Graphics), NBA (Innovation),
  grug (Delight and Fun), Primary (Social Impact), Guitar Wiz (Inclusivity); earlier: Gentler Streak, Crouton, Flighty.
