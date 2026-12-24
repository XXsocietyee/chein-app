# NATIVE-RULES — Questify / 城瘾 iOS app (binding from 12-19)

> **2026-12-19 change note (docs lead):** made the body consistent with the OD #12 override already stated below the
> header: §3.6 first bullet, R8 accent note, §3.22 contrast bullet, §4 item 32 and the §4 screenshot evidence now use the
> fixed scheme per role (player dark, merchant light) instead of "follow system" / light+dark pairs. No other rule
> changed. Docs hub: `~/Desktop/Questify-2026-v2/DOCS-INDEX.md` (snapshot in `01-规范/`). Original:
> `~/Desktop/Questify-2026-v2/_archive/2026-12-19/chein-lanes/briefs/NATIVE-RULES.md`. The repo copy
> `handoff/NATIVE-RULES.md` on native/launch-1217 still has the old wording — sync it on the next docs commit.

Owner, 12-19: "Every page needs to be optimized. We must follow the native design requirements from now on; we can't
afford any more mistakes. Establish clear rules. Thoroughly study Apple's official design guidelines. HTML is just the
visual shell; the components within it must be implemented using the appropriate, standard approaches."

Owner, 12-19 (addition): "Look at how apps like Telegram are designed. HTML can serve as a reference for the UI and UX,
but the actual implementation must adhere to the logic and guidelines of the native platform."

> **Principle.** The HTML prototype defines the UI and UX: content, flow and look. The implementation must follow
> native platform logic and the HIG. When the two disagree, the prototype wins on *what* is shown and *in what order*;
> the platform wins on *which component*, *where it sits* and *how it behaves*.

**Scope.** iPhone, SwiftUI, iOS 26+ (Liquid Glass). Applies to every PR that touches `CheinUI/Sources/**` or `App/**`.

**Status of older docs.** This file supersedes `NATIVE-STANDARD-1219.md` and `DESIGN-STANDARD-1219.md` where they
conflict. Two decisions change from DESIGN-STANDARD §3: (1) Close/Cancel sits at the **leading** edge of every sheet
*and* full-screen cover (system `.cancellationAction` placement), not top-right; (2) step-2+ back inside a sheet is the
system back of a `NavigationStack` inside the sheet, not a hand-drawn chevron. Everything else in those two docs
(copy rules, NRC/Strava spacing, A–F presentation types, invitation designs, owner component sites) still stands and is
restated below in native terms.

**Source.** Apple HIG pulled locally (123 pages, `~/.claude/skills/apple-design-review/references/hig/`). Every citation
is `file.md › Heading` and every quote was opened and string-matched in that copy on 12-19 (the files use curly
apostrophes ’). `liquid-glass.md` is a curated guide, not Apple text; Apple's wording on glass is cited from
`materials.md`, `color.md`, `layout.md`, `toolbars.md`. Where a rule is our judgment (no HIG page states it), it says
**[house rule]**.

---


> **Owner override 12-19 (OWNER-DECISIONS-1219 #12):** appearance is fixed by role, not the system — player side always dark (`.preferredColorScheme(.dark)` at the player root), merchant side always light. No in-app appearance switch. Semantic colours still apply inside each scheme; test Increase Contrast and Reduce Transparency in the fixed scheme.

## §0 Hybrid model (owner 12-19): native where it fits, custom where it creates — never one brush for everything

Every screen is classified before work starts. The class decides what may be custom.

| Class | What it covers in 城瘾 | Rule |
|---|---|---|
| **S · System-native** | App shell (tab bar, navigation, back), Settings, account, login / Sign in with Apple, age gate and guardian forms, orders, tickets list, invoices, appeals, checkout / Apple Pay / IAP, messages and chat lists (Telegram model), search, notifications and permissions, club lists and club admin, merchant dashboard lists, all pop-ups that are decisions or forms | 100 % system components (§1–§3). No custom controls; brand only through accent colour, SF Symbols, imagery in rows. |
| **H · Hybrid** (system frame + custom content) | Home / discovery hero, topic detail (cover, story), passport and stamps (badge art), team status (progress + map), roam map (MapKit + custom fog overlay), play HUD around the game view, event check-in code card, share posters, celebration moments | Frame, navigation, sheets, toolbars, buttons, lists, text: system. Content layer may be custom drawn (art, charts, maps overlays, motion), must respect Dynamic Type for text, Reduce Motion, Reduce Transparency, VoiceOver labels. Liquid Glass stays on the functional layer only. |
| **C · Creative / game** | City Monopoly board, Mist fog game, orienteering world, AR collectibles and 3D badges (RealityKit), per-topic theme looks, ceremonies | Custom renderers are allowed (SpriteKit, Metal, RealityKit, or the owner's existing HTML games inside a WKWebView). They sit inside native chrome: system close/exit in the cancellation position, pause / tools as a system sheet, Live Activity for the active run, haptics, Reduce Motion fallback. |

Named exceptions (custom versions of system components) need owner approval and are listed here: _none yet_ (candidate: centered glass invitation card).

Who works where:
- **Creative design work (HTML prototype, game visuals, motion)** → agents that can see what they make: Grok cloud agents with computer use / browser (Linux environments), or local computer use on this Mac. They iterate by looking at the rendered result, not blind code.
- **Native build, simulator verification, videos** → Grok cloud agents on the **macOS** environment (Xcode + simulator).
- **Backend, docs, data wiring** → Claude cloud routines.
- **Integration, merges, local QA** → coordinator + local Cursor lanes + the simulator tester.

## 1. Non-negotiable rules

Each rule is a MUST / MUST NOT. A PR that breaks one does not merge.

**R1 — Navigation is the system's. Back is always the system back, top-leading.**
MUST push with `NavigationStack` / `NavigationLink` / `navigationDestination`, and keep the system back button and
edge-swipe. MUST NOT hide the navigation bar on a pushed page (`.toolbar(.hidden, for: .navigationBar)`,
`.navigationBarBackButtonHidden(true)`), draw a `chevron.left` button, or put a back / 上一步 button at the bottom or in
content.
- `toolbars.md › Navigation` — "Use the standard Back and Close buttons." … "Prefer the standard symbols for each, and
  don’t use a text label that says *Back* or *Close*."
- `gestures.md › Custom gestures` — "people expect to find a Back button in a top toolbar that lets them return to the
  previous view with a single tap."
- `toolbars.md › Item groupings` — "Elements that let people return to the previous document and show or hide a sidebar
  appear at the far leading edge, followed by the view title."

**R2 — The tab bar is a system `TabView`, for navigation only, always visible on pushes.**
MUST use `TabView` + `Tab` (iOS 26 floating Liquid Glass bar), search as `Tab(role: .search)` at the trailing end,
`.tabBarMinimizeBehavior(.onScrollDown)` where content scrolls, `.tabViewBottomAccessory` for the active-play mini bar.
MUST NOT build an `HStack` dock, put an action ("+") in a tab, or hide the tab bar on a pushed page (only modals cover it).
Named exceptions:
- the tab bar hides on pushed pages, as in the approved HTML (coordinator's review of batch 25, 12-24).
- `tab-bars.md › Best practices` — "Use a tab bar to support navigation, not to provide actions."
- `tab-bars.md › Best practices` — "Make sure the tab bar is visible when people navigate to different sections of your app."
- `tab-bars.md › Phone (iOS)` — "A tab bar can include a dedicated search tab at the trailing end."

**R3 — Sheets: one at a time; Close/Cancel leading, Done trailing, both as toolbar items.**
MUST present with `.sheet` / `.fullScreenCover` / `.confirmationDialog` / `.alert`; put dismiss in
`ToolbarItem(placement: .cancellationAction)` (iOS 26: `Button(role: .close)` renders the system ✕; use
`role: .cancel` + "取消/Cancel" when the sheet edits data) and commit in `ToolbarItem(placement: .confirmationAction)`.
MUST NOT hand-draw ✕ in content, stack a sheet on a sheet, or nest navigation that "feels like an app within your app".
- `sheets.md › Mobile (iOS, iPadOS)` — "In iOS and iPadOS, for sheets with a single view, the Cancel button belongs on the
  leading edge of the top toolbar. When present, the Done button belongs on the trailing edge."
- `sheets.md › Best practices` — "Display only one sheet at a time from the main interface."
- `modality.md › Best practices` — "Let people dismiss a modal view before presenting another one."

**R4 — Type is text styles only; every screen works from xSmall to AX5.**
MUST use `.font(.largeTitle … .caption2)` (+ `.fontWeight`, `.fontDesign(.rounded)`, `.monospacedDigit()`); custom
fonts only as `Font.custom(_:size:relativeTo:)`; custom metrics via `@ScaledMetric`. MUST NOT use `.system(size:)`,
fixed `.frame(height:)` on text, `.lineLimit(1)` on meaningful text, or Light/Thin/Ultralight weights.
- `typography.md › Using system fonts` — "Consider using the built-in text styles."
- `typography.md › Supporting Dynamic Type` — "Make sure your app’s layout adapts to all font sizes."
- `accessibility.md › Vision` — "Ideally, give people the option to enlarge text by at least 200 percent" (iOS: 17 pt
  default, 11 pt minimum).

**R5 — Liquid Glass belongs to the functional layer only.**
MUST get glass from system bars, toolbars, tab bar, sheets, menus and `.buttonStyle(.glass / .glassProminent)` on
floating controls (map buttons, play HUD), grouped in `GlassEffectContainer`. MUST NOT put `.glassEffect` on cards, list
rows, backgrounds or any scrolling content, or paint an opaque/semi-opaque fill behind a bar.
- `materials.md › Liquid Glass` — "Don’t use Liquid Glass in the content layer."
- `layout.md › Visual hierarchy` — "Instead of applying a solid or semi-opaque background color beneath controls, use a
  scroll edge effect to visually elevate controls above content."
- `toolbars.md › Best practices` — "Reduce the use of toolbar backgrounds and tinted controls."

**R6 — Use the system component before building one; layout with stacks, not geometry.**
MUST use `List`/`Form`/`Section`/`LabeledContent`/`Picker(.segmented)`/`Menu`/`Toggle`/`ProgressView`/`Gauge`/`Chart`/
`Map`/`ShareLink`/`PhotosPicker`/`ContentUnavailableView`/`TipView` where they fit (§2). Layout with
`VStack/HStack/Grid/LazyVGrid/ViewThatFits/containerRelativeFrame/Layout`. MUST NOT use `GeometryReader` for ordinary
layout, `UIScreen.main.bounds`, or a full-screen `ZStack` to position chrome.
- `design-principles.md › Purpose` — "Investigate existing solutions, and avoid re-creating them."
- `branding.md › Best practices` — "**Express your brand with familiar components.**"
- `layout.md › Size classes` — "Determine layout based on size classes, not device type or orientation."

**R7 — Colour is semantic; brand colour lives in content and on the one primary action.**
MUST use system/semantic colours (`.primary`, `.secondary`, `Color(.systemGroupedBackground)`, `.tint`) and named
asset Color Sets (light, dark, and Increase Contrast variants) defined only in the token files. MUST NOT write
`Color(red:)`, `Color(.sRGB…)`, hex literals or `UIColor(red:)` outside `CheinDesign/`, `DesignSystem/`, `Theme/`.
- `color.md › System colors` — "Avoid hard-coding system color values in your app."
- `dark-mode.md › Dark Mode colors` — "Avoid using hard-coded color values or colors that don’t adapt."
- `color.md › Best practices` — "If you define a custom color, make sure to supply light and dark variants, and an
  increased contrast option for each variant"

**R8 — One primary action per view; it is a system button style.**
MUST style the primary action with `.buttonStyle(.glassProminent)` (floating) or `.borderedProminent` (in content),
tinted with the accent token (owner: white primary button; accent resolves to white in dark appearance and to label
black in light, i.e. on the merchant side). At most two prominent buttons per view; destructive uses `role: .destructive`.
Every tappable thing is a `Button`/`NavigationLink`/`Menu`, ≥ 44×44 pt.
- `buttons.md › Style` — "Keep the number of prominent buttons to one or two per view."
- `toolbars.md › Actions` — "Only specify one primary action, and put it on the trailing side of the toolbar."
- `buttons.md › Best practices` — "As a general rule, a button needs a hit region of at least 44x44 pt"

**R9 — Labels, not explanations. Teach with TipKit and interaction.**
MUST keep titles short (< 15 chars in a toolbar), buttons as verbs, at most one secondary line per section. First-use
guidance is a TipKit `TipView`/`.popoverTip`, never a grey paragraph. MUST NOT ship explanatory paragraphs, "原型/演示/
模拟" text, developer words, or "点击" (say 轻点/tap).
- `design-principles.md › Simplicity` — "Choose exactly the words you need to convey a concept or label a control."
- `onboarding.md › Best practices` — "Teach through interactivity."
- `toolbars.md › Titles` — "keep the title under 15 characters long so you leave enough room for other controls."

**R10 — Status lives next to its item; alerts are rare; never a blank or blocking screen.**
MUST show loading as layout + `.redacted(reason: .placeholder)` skeletons or `ProgressView`, empty/error as
`ContentUnavailableView` with an action, and status inline (dot + word, row value). MUST NOT use alerts for information,
full-screen spinners that block the tab bar, or custom HUD toasts for errors.
- `feedback.md › Best practices` — "Consider integrating status feedback into your interface."
- `alerts.md › Best practices` — "Avoid using an alert merely to provide information."
- `writing.md › Best practices` — "**Provide clear next steps on any blank screens.**"

**R11 — Haptics, never UI sound; motion is purposeful, interruptible and honours Reduce Motion.**
MUST use `.sensoryFeedback` with the documented meaning (`.success`/`.error`/`.warning` for outcomes, `.selection` for
value changes, `.impact` for physical moments), system transitions (`.navigationTransition(.zoom)`,
`.matchedTransitionSource`), springs, `.symbolEffect`; branch on `accessibilityReduceMotion`. MUST NOT play UI sound
effects (owner rule), block input during an animation, or add looping decorative motion.
- `playing-haptics.md › Best practices` — "Use system-provided haptic patterns according to their documented meanings."
- `motion.md › Providing feedback` — "**Let people cancel motion.**"
- `accessibility.md › Cognitive` — "ensure your app or game responds by reducing automatic and repetitive animations,
  including zooming, scaling, and peripheral motion."

**R12 — Accessible by construction.**
MUST give every icon-only control an `accessibilityLabel`, keep 44 pt targets, meet 4.5:1 contrast for text ≤ 17 pt and
3:1 for ≥ 18 pt or bold (custom colours aim for 7:1), never encode state in colour alone, support Reduce Transparency and
Increase Contrast, and put a visible button beside every gesture. MUST NOT use `.onTapGesture` where a `Button` belongs.
- `accessibility.md › Mobility` — "if you use a swipe gesture to dismiss a view, also make a button available so people
  can tap or use an assistive device."
- `accessibility.md › Vision` — "Offer visual indicators, like distinct shapes or icons, in addition to color to help
  people perceive differences in function and changes in state."
- `dark-mode.md › Dark Mode colors` — "For custom foreground and background colors, strive for a contrast ratio of 7:1,
  especially in small text."

**R13 — The system owns system surfaces: share, payments, sign-in, permissions, notifications.**
MUST use `ShareLink`, `PayWithApplePayButton`, StoreKit views + default purchase sheet, `SignInWithAppleButton`,
system permission alerts at first use, `UNNotification*`. MUST NOT draw a share panel, Apple Pay / Sign in with Apple
button, purchase confirmation, or a fake permission dialog; never ask permission at launch.
- `activity-views.md › Best practices` — "Avoid creating duplicate versions of common actions that are already available
  in the activity view."
- `apple-pay.md › Using Apple Pay buttons` — "Don’t create custom Apple Pay button designs or try to replicate the
  Apple-provided ones."
- `privacy.md › Requesting permission` — "**Avoid requesting permission at launch unless the data or resource is required
  for your app to function.**"

**R14 — Never lose context; every entity is tappable.** [house rule, grounded in HIG]
MUST let people return to where they came from (notification → sheet → the list/map behind it), restore state on
relaunch (`@SceneStorage`, path persistence), and make every club / person / stop / merchant / ticket a
`NavigationLink` or `Button` wherever it appears, with a `.contextMenu(menuItems:preview:)` on cards and rows.
- `launching.md › Best practices` — "Restore the previous state when your app restarts so people can continue where they
  left off."
- `design-principles.md › Familiarity` — "Once you establish a behavior or appearance for an element, apply it
  throughout your design."
- `context-menus.md › Best practices` — "Always make context menu items available in the main interface, too."

**R15 — Active play lives outside the app too.**
A running play session MUST start a Live Activity (Lock Screen + Dynamic Island compact/minimal/expanded) and show the
in-app `.tabViewBottomAccessory` mini bar; sessions are ≤ 8 h; updates only when content changes.
- `live-activities.md › Best practices` — "Live Activities work best for tracking short to medium duration activities
  that don’t exceed eight hours."
- `live-activities.md › Starting, updating, and ending a Live Activity` — "Update a Live Activity only when new content
  is available."

---

## 2. HTML is the visual shell — pattern → native component

Read across: the prototype pattern on the left is *what to show*; the middle column is *how to build it*; the right
column lists what must not be hand-built. "Kit" = our shared CheinUI wrapper, which itself must be built from the API
in the middle column.

| HTML-prototype pattern | Build it with (SwiftUI, iOS 26) | MUST NOT hand-build |
|---|---|---|
| Custom header bar (title + icons) | `NavigationStack` + `.navigationTitle` + `.navigationBarTitleDisplayMode(.large)` on tab roots, `.inline` on pushes; `.navigationSubtitle` for a status line; `.toolbar { ToolbarItem(placement: .topBarLeading/.topBarTrailing/.principal) }`, groups split by `ToolbarSpacer(.fixed)`; ≤ 3 groups | `HStack` header in content, `.toolbar(.hidden …)` + overlay bar, background fill behind the bar |
| Collapsing large title / hero | System large title collapse; hero image with `.backgroundExtensionEffect()`; scroll edge via `.scrollEdgeEffectStyle(.soft/.automatic, for: .top)` | Offset-driven fake title, `GeometryReader` scroll tracking for the title |
| Back chevron | The system back (automatic on push); in a sheet, a `NavigationStack` inside the sheet gives step-2+ back | `Button { dismiss() } label: { Image(systemName: "chevron.left") }`, text "返回/Back", bottom "上一步" |
| × close | `ToolbarItem(placement: .cancellationAction) { Button(role: .close) { dismiss() } }` (✕ glass, leading); editing sheets: `Button("取消/Cancel", role: .cancel)` | `CheinRoundButton(systemName: "xmark")` / `CYCircleButton.close` in content, ✕ top-right on some sheets and top-left on others |
| Sheet kit A (alert) | `.alert(title, isPresented:, actions:, message:)`; ≤ 3 buttons; `role: .cancel` / `.destructive` | Custom centred card for confirmations |
| Sheet kit B (action choice) | `.confirmationDialog` (system adds Cancel; destructive first, red) | Custom bottom action list |
| Sheet kit C/D (compact / medium sheet, invitation card) | `.sheet` + `.presentationDetents([.medium, .large])` or `[.height(h)]` measured, `.presentationDragIndicator(.visible)` when resizable, `.presentationBackgroundInteraction(.enabled(upThrough: .medium))` over maps, toolbar Close/Done; invitation = sheet whose content is a `ScrollView` of sections (avatar, `LabeledContent` rows, quote) | Draggable custom panel, `ZStack` overlay "sheet", custom dimming, custom grabber |
| Sheet kit E (full-screen) | `.fullScreenCover` with its own `NavigationStack` + `.cancellationAction` Close | Full-screen `ZStack` with ✕ drawn at top-right |
| Sheet kit F (push detail) | `NavigationLink(value:)` + `.navigationDestination(for:)`; card → detail with `.matchedTransitionSource(id:in:)` + `.navigationTransition(.zoom(sourceID:in:))` | Custom expand animation with `matchedGeometryEffect` across screens |
| Cards (MP-style) | A `Button`/`NavigationLink` whose label is a `VStack` on `.background(.background.secondary, in: .rect(cornerRadius: 20, style: .continuous))` (or `ContainerRelativeShape`); content-layer depth via standard materials only; `.contextMenu(menuItems:preview:)` | `.glassEffect` on a card, `.onTapGesture` on a card, borders + shadows stacks |
| List rows with chevrons | `List` (`.insetGrouped` for settings-like, `.plain` for feeds) with `NavigationLink` (system chevron), `LabeledContent` for value rows, `Label` for icon+title, `.swipeActions`, `.listRowSeparator` defaults | `Image(systemName: "chevron.right")` drawn in a row, custom `Divider()` lines, fixed row heights |
| Step pills (1 · 2 · 3) | Steps advance in place inside a `NavigationStack` (system back), title names the step; if progress matters, `ProgressView(value:total:)` in `.toolbar(.principal)` or `.navigationSubtitle("2/4")` | Pill rows, page dots for steps, bottom "上一步" |
| Segmented tabs | `Picker(selection:) { … }.pickerStyle(.segmented)` (≤ 5 segments, nouns); switching whole app areas = `TabView` | Custom sliding underline tabs |
| Chips / filters | Search: `.searchScopes` / `.searchable(text:tokens:)`; list filters: `Menu` with `Picker` inside (toolbar "filter" button, `line.3.horizontal.decrease`); multi-select toggles: `Toggle(isOn:).toggleStyle(.button)` in a horizontal `ScrollView` | Hand-drawn chip `HStack` with `.onTapGesture`; switches outside lists |
| Badges / status pills | Tab/row counts: `.badge(n)`; status: `Label(text, systemImage: "circle.fill")` with `.symbolRenderingMode(.hierarchical)` + semantic colour + text (dot + word) | Fake red dots mimicking system badges (`notifications.md › Badging`), colour-only status |
| Progress bars | `ProgressView(value:total:)` (`.linear`), `Gauge(value:in:)` for a value in a range (`.accessoryCircularCapacity` for rings) | `Capsule` + width math in `GeometryReader`, hand-drawn rings |
| Stat tiles / big numbers | `Grid` / `LazyVGrid` of `VStack { Text(value).font(.largeTitle.bold()).monospacedDigit().contentTransition(.numericText()); Text(label).font(.subheadline).foregroundStyle(.secondary) }`; trends: Swift Charts `Chart { BarMark/LineMark/SectorMark }` | Bordered tables, fixed-size number boxes, chart drawn with `Path` |
| Timelines (per-stop progress, order history) | `List` / `LazyVStack` rows with leading SF Symbol state (`checkmark.circle.fill` / `circle` / `circle.dotted`) and `DisclosureGroup` for collapsed answers | Absolute-positioned dots and lines in a `ZStack` |
| Avatar stacks | `HStack(spacing: -8)` of `AsyncImage` circles at `@ScaledMetric` size with `.overlay(Circle().stroke(.background, lineWidth: 2))`, `+n` as `Text`; one `accessibilityElement(children: .combine)` with "4 位成员 / 4 members" | Fixed 28 pt images, per-avatar unlabeled elements |
| Maps with markers | `Map(position:selection:) { Marker / Annotation / UserAnnotation / MapPolyline / MapPolygon }`, `.mapStyle(.standard(emphasis: .muted))`, `.mapControls { MapUserLocationButton(); MapCompass() }`, `.mapCameraBounds`, place detail as a sheet with `.presentationBackgroundInteraction`, cluster when zoomed out | Static image maps, custom pins drawn in a `ZStack` over an image, HUD permanently covering the Apple logo/legal link |
| QR / ticket codes | Code image generated with CoreImage (`CIQRCodeGenerator`) shown in a sheet with `.interpolation(.none)`, brightness boost on present; Wallet: `AddPassToWalletButton`; App Clip Codes only Apple-generated | Pixel-drawn QR, custom "add to wallet" art |
| Toasts | Prefer inline status. For a non-critical confirmation of a user action ("已复制"): one shared kit banner floating above the tab bar on `.glassEffect` (functional layer), auto-hide ≥ 4 s, `AccessibilityNotification.Announcement`, plus `.sensoryFeedback(.success)`; errors that need action → `.alert` or inline | Per-screen toasts, toasts for errors, "Saved!" for every success (`feedback.md`) |
| Empty / error / loading | `ContentUnavailableView(label:description:actions:)` (+ `.search`); `.redacted(reason: .placeholder)` skeleton rows; `ProgressView()` only when content cannot be shaped; `.refreshable` | Grey paragraph explaining emptiness, full-screen spinners, "加载中…" alone |
| Forms | `Form` + `Section(header:footer:)` + `TextField(prompt:)`/`SecureField`/`TextEditor`/`DatePicker(.compact)`/`Picker`/`Toggle`/`Stepper`; `@FocusState` + `.onSubmit`; `.keyboardType` / `.textContentType`; inline validation in the section footer | Bordered custom inputs, placeholder-only fields, custom switches |
| Search bar | `.searchable(text:placement:prompt:)` (bottom toolbar on iPhone by default), `Tab(role: .search)` for global search, `.searchSuggestions`, `.searchScopes`, tokens | `TextField` with a magnifier in a rounded rect + hand-drawn clear ✕ |
| Floating action / dock buttons | `.toolbar { ToolbarItem(placement: .bottomBar) }`, `.tabViewBottomAccessory { … }`, or a floating `Button` with `.buttonStyle(.glassProminent)` in `.safeAreaInset(edge: .bottom)` | `ZStack` + `.offset` + custom shadow button, custom bottom dock |
| Hold-to-confirm (end run, delete) | `.confirmationDialog` with a destructive role (default); hold is an *extra* path: `Button` + `.onLongPressGesture(minimumDuration:)` with `ProgressView` fill and `.sensoryFeedback(.impact)`; under VoiceOver an `accessibilityAction` performs it | Hold as the only way to end/delete |
| Share sheet | `ShareLink(item:subject:message:preview:)`, toolbar `square.and.arrow.up`; poster images via `ImageRenderer` as the item | Custom share grid, duplicate "copy link" buttons |
| Image galleries | `ScrollView(.horizontal)` + `LazyHStack` + `.scrollTargetBehavior(.viewAligned)` (peek next), full-screen viewer as `.fullScreenCover` with zoom transition; page dots via `TabView(.page)` only for ≤ 10 ordered pages; picking: `PhotosPicker` | Custom pager with drag math, hidden scroll indicators replaced by drawn dots |
| Countdowns / timers | `Text(timerInterval:countsDown:)` / `Text(.now, style: .timer)` with `.monospacedDigit()`; `ProgressView(timerInterval:)` | `Timer.publish` re-rendering a string every second |
| Live play HUD | `fullScreenCover` (or root) `Map` + floating glass controls in `GlassEffectContainer` (`.buttonStyle(.glass)`), `.safeAreaInset` panels, `.persistentSystemOverlays(.hidden)` only during play; mirrored in a Live Activity + `.tabViewBottomAccessory` mini bar; `.defersSystemGestures` only if accidental exits are measured | Glass on content panels, hand-built status bars, a HUD that covers the map attribution permanently |
| Pop-up purchase / pass | StoreKit `ProductView` / `StoreView` / `SubscriptionStoreView` for digital; `PayWithApplePayButton` first for real-world goods | Custom price buttons that look like Apple's, custom confirmation sheets |
| Sign-in | `SignInWithAppleButton(.continue)` styled `.white` on dark, same size as other options; passkeys via `ASAuthorization` | Drawn Apple logo, password step on the Apple path |

### 2.1 Reference app: Telegram (iOS 26)

Observed on Mobbin 12-19 (Telegram iOS: Chats list, edit/selection mode, delete confirmation, chat screen, Storage
Usage; e.g. https://mobbin.com/screens/e94c1d83-7bbc-49d3-ad3e-9c7c5338cfce,
https://mobbin.com/screens/e6cca505-dbeb-41aa-8c25-309e7cb0bc0a,
https://mobbin.com/screens/f526aeb7-497d-4b63-ab9b-4907782ceeca) plus the coordinator's notes. Copy the *logic*; the look
is ours.

| Telegram element | What it shows us | Our SwiftUI implementation |
|---|---|---|
| Floating glass tab bar with search as a separate glass button at the trailing end | Search is a destination, not a field on every page | `TabView { Tab(…); Tab(role: .search) { SearchScreen() } }` |
| Glass toolbar buttons over content: "Edit" leading, compose/new trailing (grouped pair) | Actions float on glass; no header background | `ToolbarItem(placement: .topBarLeading) { EditButton() }`, `ToolbarItemGroup(placement: .topBarTrailing) { … }`, `ToolbarSpacer` between groups |
| Title "Chats" centred; replaced by "Updating…" + spinner while loading | Status lives in the title area, not a banner | `.navigationTitle` + `ToolbarItem(placement: .principal) { if syncing { HStack { ProgressView(); Text("更新中…") } } }` (or `.navigationSubtitle`) |
| Full-width search field under the title | Local search inline above the list it searches | `.searchable(text:, placement: .navigationBarDrawer(displayMode: .always))` on list screens that need it |
| Segmented filter (All / folder) under search | Folders are filters of one list, not separate pages | `.searchScopes` or `Picker(.segmented)` in the list header |
| Rows: 54 pt avatar, name + time on line 1, preview on line 2, trailing badge / OPEN capsule, separators inset to the text | Dense, consistent rows; separators start at the text | `List(.plain)` row: `HStack { avatar(@ScaledMetric 54); VStack(alignment: .leading) { HStack { Text(name).font(.headline); Spacer(); Text(time).font(.subheadline).foregroundStyle(.secondary) }; Text(preview).font(.subheadline).foregroundStyle(.secondary).lineLimit(2) } }`; trailing `.badge(n)` or `Button("打开").buttonStyle(.borderedProminent).controlSize(.small)`; `.alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }` on the text |
| Skeleton rows while loading | Shape first, data later | `.redacted(reason: .placeholder)` on placeholder rows |
| Transient glass banner above the tab bar ("New Login Allowed…", "Message copied to clipboard") instead of alerts | Non-critical confirmations do not interrupt | The single shared kit banner (§2 Toasts) |
| Destructive confirm: centred action sheet with red options + separate Cancel | Choices for an intentional action use an action sheet | `.confirmationDialog(… ) { Button("仅为我删除", role: .destructive) …}` |
| Settings: inset-grouped sections, coloured rounded-square SF Symbol icons, trailing values ("Off", "English", "85"), chevrons | Settings are a `Form`, values trailing | `Form { Section { NavigationLink { … } label: { LabeledContent { Text("关闭") } label: { Label("通知", systemImage: "bell.fill") } } } }` with a kit `SettingsIcon` (white symbol on a rounded square of a semantic colour) |
| Message long-press: context menu with a reaction bar on top, menu (Reply, Copy, Pin, Forward, Delete red, Select), hint row at the bottom | Long-press = preview + menu; destructive last and red | `.contextMenu { Section { … } Section { Button("删除", role: .destructive) } } preview: { MessagePreview() }`; reaction bar is part of the preview view |
| Selection mode: "Done" leading in glass, checkmark circles on rows, bottom glass actions (Read / Archive / Delete) | Edit mode is system; bulk actions sit in the bottom toolbar | `List(selection:)` + `.environment(\.editMode, …)`, `ToolbarItemGroup(placement: .bottomBar) { … }`, `.navigationTitle("已选 1 项")` |
| Chat screen: glass circle back (with unread count), centred glass capsule title + subtitle ("last seen…"), avatar trailing | System back, title/subtitle, identity trailing | System back; `ToolbarItem(placement: .principal) { VStack { Text(name).font(.headline); Text(status).font(.caption).foregroundStyle(.secondary) } }`; avatar as `ToolbarItem(placement: .topBarTrailing)` `NavigationLink` to the profile |
| Attachment + mic glass buttons around a capsule input | Composer is a floating functional layer | `.safeAreaInset(edge: .bottom) { GlassEffectContainer { HStack { Button(…paperclip).buttonStyle(.glass); TextField("消息", text:, axis: .vertical); Button(…mic).buttonStyle(.glass) } } }` |

### 2.2 Native vs look-alike

**Rule.** "Native" is decided by *how a screen is built and whether it behaves like the system* — navigation, back
swipe, gestures, Dynamic Type, VoiceOver, Reduce Motion, Reduce Transparency, Increase Contrast — not by how it looks.
A screen that looks like iOS but is a `ZStack` of drawn shapes is not native; a branded screen built from `TabView`,
`NavigationStack`, `List`, `.sheet` and system controls is. Web/React/Expo imitations (Liquid Glass recreated in React,
Expo-GL carousels, CSS dither backgrounds) are **inspiration only**; on iOS, use the real API.
`design-principles.md › Purpose` — "Investigate existing solutions, and avoid re-creating them." ·
`branding.md › Best practices` — "If you need to customize a component’s appearance to reflect your brand, ensure that
details like sizing, placement, and behavior continue to preserve a familiar experience that’s appropriate for the
platform."

**Shaders and custom drawing** (`Shape`, `Canvas`, Metal `colorEffect`/`distortionEffect`/`layerEffect`) are allowed
only for content and signature moments (play map art, collectible stamps, hero backgrounds) and never for a control the
system provides (buttons, tabs, bars, sheets, toggles, progress, pickers). Every such effect has a Reduce Motion path
(static or off) and, if translucent, a Reduce Transparency path (opaque).

| Owner reference (web / Expo look) | SwiftUI on iOS |
|---|---|
| Activity rings | `Gauge(value:in:)` with `.gaugeStyle(.accessoryCircularCapacity)` for a single value; multi-ring = custom `Circle().trim(from:0,to:p).stroke(style: StrokeStyle(lineWidth:, lineCap: .round))` arcs (content layer) with `accessibilityValue`; breakdowns = Swift Charts `SectorMark(angle:innerRadius:)` |
| Split-the-bill list with a Split button | `List` rows (`LabeledContent` for amounts, `.swipeActions`) + `Button("拆分")` → `.sheet` with `.presentationDetents([.medium, .large])`; row → detail via `.matchedTransitionSource(id:in:)` + `.navigationTransition(.zoom(sourceID:in:))` |
| 3D card with tier segmented control and floating "Activate card" capsule | Card in content: `.rotation3DEffect` driven by drag (springs back, interruptible) or `.scrollTransition { $0.rotation3DEffect(…) }` in a paging rail; tiers = `Picker(.segmented)`; CTA = `.safeAreaInset(edge: .bottom) { Button("激活").buttonStyle(.glassProminent).controlSize(.large) }`; Reduce Motion → no tilt |
| Image carousel with depth | `ScrollView(.horizontal) { LazyHStack { … }.scrollTargetLayout() }` + `.scrollTargetBehavior(.viewAligned)` + `.scrollTransition`/`.visualEffect` (scale/blur/offset by phase); optional Metal `layerEffect` for the signature card only; Reduce Motion → plain paging |
| Dither / wave backgrounds | Metal `colorEffect`/`layerEffect` on a background view in the **content layer only**, `TimelineView(.animation)` paused under Reduce Motion (static frame), never behind text without a scrim that meets contrast |
| Liquid Glass tab bar with expandable cards and status menu | iOS 26 `TabView` tab bar (system glass) + `.tabViewBottomAccessory` for the expandable status (tap → sheet with detents) + `Menu` in the toolbar for status choices + `.searchable` list; never a custom glass dock |

---

## 3. Per-area rules

### 3.1 Navigation and tab bar
- Tabs: ≤ 5, one-word labels, filled symbols, `Tab(role: .search)` last. Owner's avatar tab = a `Tab` whose label is the
  avatar image (keep text label for accessibility). `tab-bars.md › Best practices`: "Use single words whenever
  possible." · "Avoid overflow tabs."
- Never disable or hide a tab; show `ContentUnavailableView` inside. `tab-bars.md › Best practices`: "Don’t disable or
  hide tab bar buttons, even when their content is unavailable."
- Large titles on tab roots, inline on pushes. `toolbars.md › Phone (iOS)`: "Use a large title to help people stay
  oriented as they navigate and scroll."
- Each tab owns a `NavigationStack(path:)`; deep links append to the path (never present a page as a sheet to "fake"
  navigation). Path is persisted (R14).
- Segmented control switches subviews, never app sections. `segmented-controls.md › Mobile (iOS, iPadOS)`: "For
  switching between completely separate sections of an app, use a [tab bar](tab-bars.md) instead."
- Page dots only for ordered pages ≤ 10. `page-controls.md › Best practices`: "Page controls don’t represent
  hierarchical or nonsequential page relationships."

### 3.2 Toolbars and Liquid Glass (functional layer only)
- Toolbar = actions for the current view; ≤ 3 groups; symbols without borders; text only for Edit/Done-type actions.
  `toolbars.md › Item groupings`: "In general, aim for a maximum of three." · `toolbars.md › Actions`: "Prefer
  system-provided symbols without borders."
- Primary (Done/Submit) trailing in `.prominent` style. `toolbars.md › Actions`: "Use the `.prominent` style for key
  actions such as Done or Submit."
- No manual overflow; put secondary actions in a `Menu` labelled `ellipsis` (system More). `toolbars.md › Best
  practices`: "Don’t add an overflow menu manually".
- Glass variants: `.regular` default; `.clear` only over maps/photos/video, with 35 % dim over bright content.
  `materials.md › Liquid Glass`: "Only use clear Liquid Glass for components that appear over visually rich
  backgrounds." · "If the underlying content is bright, consider adding a dark dimming layer of 35% opacity."
- Tint on glass: one control per view. `color.md › Liquid Glass color`: "Refrain from adding color to the background of
  multiple controls."
- Content-layer depth uses standard materials (`.ultraThinMaterial … .thickMaterial`) or `.background.secondary`.
  `materials.md › Mobile (iOS, iPadOS)`: "iOS and iPadOS continue to provide four standard materials — ultra-thin, thin,
  regular (default), and thick — which you can use in the content layer".
- Scroll edge effect, one per view, automatic style first. `scroll-views.md › Scroll edge effects`: "Apply one scroll
  edge effect per view." · "Prefer the automatic scroll edge effect style."
- Custom glass shapes must be concentric with the bar/sheet (`ContainerRelativeShape`, `.rect(cornerRadius:style:.continuous)`).
  `toolbars.md › Best practices`: "ensure that its corner radius is also concentric with the bar’s corners."

### 3.3 Sheets and modality (A–F)
| Kit | When | API | Dismiss / confirm |
|---|---|---|---|
| A | Critical, actionable info; ≤ 3 buttons | `.alert` | system |
| B | Choices about an action the user started | `.confirmationDialog` | system Cancel at bottom |
| C | Quick scoped task / invitation preview | `.sheet` + `.medium` (or measured `.height`) + `.large` | `.cancellationAction` Close, `.confirmationAction` Done |
| D | Content-heavy sheet (Revolut tall sheet) | `.sheet` + `.large` (+ `.medium` start) | same |
| E | In-depth task, live play, media | `.fullScreenCover` + own `NavigationStack` | `.cancellationAction` Close (leading) |
| F | Drill-in | push (`NavigationLink`) | system back |
- One sheet at a time; to go from sheet X to sheet Y, set X's item to nil, then present Y (`onDismiss` or a single
  `@State var route: SheetRoute?`). `sheets.md › Best practices`: "If something people do within a sheet results in
  another sheet appearing, close the first sheet before displaying the new one."
- Done always paired with Cancel/Back; never Cancel + Done + Back together. `sheets.md › Best practices`: "Avoid showing
  all three buttons — Cancel, Done, and Back — together."
- Back never dismisses. `sheets.md › Anatomy`: "It isn’t intended to dismiss a sheet."
- Grabber on resizable sheets; swipe-to-dismiss on; unsaved changes → `.interactiveDismissDisabled(hasChanges)` +
  confirmation dialog. `sheets.md › Mobile (iOS, iPadOS)`: "Include a grabber in a resizable sheet." · "If people have
  unsaved changes in the sheet when they begin swiping to dismiss it, use an action sheet to let them confirm their action."
- Compose/editor sheets: `.large` only. `sheets.md › Mobile (iOS, iPadOS)`: "the compose sheets in Messages and Mail
  display only at full height".
- Every sheet has a `navigationTitle` naming its task. `modality.md › Best practices`: "When you provide a title that
  names the modal view’s task … you can help people keep their place in your app."
- Long flows are not sheets. `sheets.md › Best practices`: "For complex or prolonged user flows, consider alternatives to
  sheets."
- No popovers on iPhone (they become sheets). `popovers.md › Mobile (iOS, iPadOS)`: "Avoid displaying popovers in
  compact views." (TipKit `.popoverTip` is the exception — system-managed.)
- Over a map, use `.presentationBackgroundInteraction(.enabled(upThrough: .medium))` so the map stays usable, and keep
  the selected stop visible. `maps.md › Displaying place cards in a map`: "**Keep the location on your map visible when
  displaying a place card.**"

### 3.4 Lists, collections, cards
- Text content → `List`; image-heavy → `LazyVGrid`. `lists-and-tables.md › Best practices`: "Prefer displaying text in a
  list or table." · `collections.md › Best practices`: "Use the standard row or grid layout whenever possible."
- Drill-in rows use the system disclosure indicator (via `NavigationLink`). `lists-and-tables.md › Mobile (iOS, iPadOS,
  visionOS)`: "If you need to let people drill into a list or table row’s subviews, use a disclosure indicator accessory
  control."
- Rows: one title, one secondary line, status as dot + word; height grows with text (never fixed). `layout.md ›
  Adaptability`: "table rows or other containers may need to grow in height so that text isn’t cropped".
- NRC/Strava spacing [house rule, from DESIGN-STANDARD]: 20 pt side margins on `ScrollView` content (List keeps system
  insets), 28–32 pt between sections, card padding 16–20 pt, two-line rows ≥ 56 pt minimum (rows grow). Use spacing
  tokens from `CheinTokens`, not literals.
- Swipe actions on rows that have per-item actions (`.swipeActions(edge: .trailing)` destructive last); every swipe
  action also in the context menu or detail. `designing-for-ios.md › Best practices`: "it’s especially important to let
  people swipe to navigate back or initiate actions in a list row."
- Context menus: ≤ 3 groups, destructive last, preview shaped like the card. `context-menus.md › Best practices`: "In
  general, you don’t want more than about three groups in a context menu." · `context-menus.md › Mobile (iOS, iPadOS)`:
  "Prefer a graphical preview that clarifies the target of a context menu’s commands."
- No same-axis nested scroll views. `scroll-views.md › Best practices`: "Avoid putting a scroll view inside another
  scroll view with the same orientation."
- Horizontal rails peek the next item (`.scrollTargetBehavior(.viewAligned)` + `.contentMargins`).

### 3.5 Typography
- Default text styles (pt at Large): Large Title 34, Title1 28, Title2 22, Title3 20, Headline 17 semibold, Body 17,
  Callout 16, Subhead 15, Footnote 13, Caption1 12, Caption2 11 (`typography.md › Specifications`). Body scales 14 → 53
  (AX5).
- Floor: 11 pt; no text below Caption2. `typography.md › Ensuring legibility`: "Follow the recommended default and
  minimum text sizes for each platform".
- Weights Regular/Medium/Semibold/Bold only. `typography.md › Ensuring legibility`: "prefer Regular, Medium, Semibold, or
  Bold font weights, and avoid Ultralight, Thin, and Light font weights".
- ≤ 2 text sizes per card [house rule]; big numbers `.monospacedDigit()` + `.contentTransition(.numericText())`.
- At AX sizes, rows stack (`ViewThatFits` / `dynamicTypeSize.isAccessibilitySize`), grids drop columns. `typography.md ›
  Supporting Dynamic Type`: "Reduce the number of columns when the font size increases to avoid truncation and enhance
  readability."
- Don't truncate in scroll regions. `typography.md › Supporting Dynamic Type`: "Avoid truncating text in scrollable
  regions unless people can open a separate view to read the rest of the content."
- Don't hand-set `.tracking` on SF; the system tracks per size (`typography.md › Specifications`).
- Chrome may cap with `.dynamicTypeSize(...DynamicTypeSize.accessibility2)` only on bar items and Live Activity, never
  on content.

### 3.6 Colour and dark mode
- **Appearance is fixed by role (OD #12, overrides the HIG default):** player side always dark
  (`.preferredColorScheme(.dark)` at the player root), merchant side always light; the app ignores the system setting.
  No in-app theme switch — this part of the HIG still holds: `dark-mode.md › Best practices`: "Avoid offering an
  app-specific appearance setting." (Game "looks" for play are content themes, not an app appearance.) Still define
  every colour with light, dark and Increase Contrast variants so the tokens stay correct in either fixed scheme.
- Backgrounds: grouped lists `systemGroupedBackground`/`secondarySystemGroupedBackground`; cards secondary. `color.md ›
  Mobile (iOS, iPadOS)`: "use the grouped background colors … when you have a grouped table view".
- Text: `.primary` / `.secondary` / `.tertiary` (tertiary = unavailable). `labels.md › Best practices`: "Use
  system-provided label colors to communicate relative importance."
- Accent only for interactive elements, CTAs, selected tab, badges. `branding.md › Best practices`: "**Apply your app’s
  accent color judiciously.**" · `color.md › Best practices`: "using the same or similar color to stylize noninteractive
  text is confusing."
- Over colourful content (maps, covers), bars and buttons stay monochrome. `tab-bars.md › Best practices`: "If your app
  already has bright, colorful content in the content layer, prefer a monochromatic appearance for tab bars".
- Contrast gates (§3.20).

### 3.7 Layout, spacing, safe areas, reach
- Respect safe areas; only backgrounds/maps ignore them. `layout.md › Guides and safe areas`: "Respecting the safe area
  is essential to make sure system UI and hardware features like the Dynamic Island don’t obstruct content and controls."
- Full-bleed media runs under bars. `layout.md › Visual hierarchy`: "For full-screen background content, be sure to
  extend it underneath sidebars, toolbars, and tab bars".
- Primary actions low (thumb zone): bottom toolbar, `.safeAreaInset(edge: .bottom)`, tab accessory.
  `designing-for-ios.md › Best practices`: "it tends to be easier and more comfortable for people to reach a control when
  it’s located in the middle or bottom area of the display".
- Group with space, not chrome. `layout.md › Visual hierarchy`: "you might use negative space, container shapes, or
  separator lines to show which elements are related".
- One focal element per screen (big number, map, cover, inviter) [house rule].
- Size classes, not device checks; no fixed widths. `layout.md › Size classes`.

### 3.8 Motion
- Use system transitions first: push, sheet, `.navigationTransition(.zoom)` for card → detail, `.contentTransition`,
  `.symbolEffect(.bounce)` on state change. `motion.md › (intro)`: "Many system components automatically include motion".
- Purpose test: every animation explains a change of place, state or hierarchy. `motion.md › Best practices`: "Don’t add
  motion for the sake of adding motion."
- Brief and interruptible: springs (`.smooth`, `.snappy`), no completion gating. `motion.md › Providing feedback`:
  "**Aim for brevity and precision in feedback animations.**"
- Dismiss on the axis it entered. `motion.md › Providing feedback`: "if someone reveals a view by sliding it down from
  the top, they don’t expect to dismiss the view by sliding it to the side."
- Reduce Motion: fades replace slides/zooms, no bounce, no blur animation. `accessibility.md › Cognitive`: "Replacing
  transitions in x-, y-, and z-axes with fades to avoid motion".
- No custom motion on frequent interactions. `motion.md › Providing feedback`: "**In apps, generally avoid adding motion
  to UI interactions that occur frequently.**"
- Prototype motion (owner sites transitions.dev / beui) is reproduced with SwiftUI springs + system transitions; no
  keyframe fakery (memory: no new keyframes / layout transitions).

### 3.9 Haptics (no UI sound)
- Vocabulary [house rule, per `playing-haptics.md`]: `.success` = join / check-in / purchase done; `.error` = failed
  action; `.warning` = destructive confirm shown; `.selection` = picker/segment/filter change; `.impact(.light)` =
  snap/drag landing; `.impact(.medium)` = stop reached in play. Nothing else. System controls already play their own.
  `playing-haptics.md › Phone (iOS)`: "Use standard UI components — like [toggles](toggles.md), [sliders](sliders.md),
  and [pickers](pickers.md) — that play Apple-designed system haptics by default."
- Pair every haptic with a visual change. `playing-haptics.md › Best practices`: "Prefer using haptics to complement
  other feedback in your app or game."
- Sparse. `playing-haptics.md › Best practices`: "Avoid overusing haptics."
- No haptics during camera / AR scanning. `playing-haptics.md › Best practices`: "Ensure that haptic vibrations don’t
  disrupt experiences involving device features like the camera, gyroscope, or microphone."
- No UI sound effects (owner 12-05). Media/voice playback (chat voice, previews) is not UI sound; mark with
  `// native-ok: media playback`.

### 3.10 Writing and copy
- Labels, not explanations; one secondary line max (≤ 18 Chinese characters); policy behind ⓘ / a "规则" row.
  `writing.md › Getting started`: "Check each word to be sure it needs to be there. If you can use fewer words, do so."
- Buttons are verbs ("加入", "Join"). `writing.md › Best practices`: "When labeling buttons and links, it’s almost always
  best to use a verb."
- Capitalisation (English): **Title Case** for navigation titles, tab labels, menu items, alert titles, toolbar text
  buttons, notification titles; **Sentence case** for button labels in content, section headers, descriptions, errors,
  permission strings, notification bodies. `writing.md › Best practices`: "Choose a style for each UI element type and use
  it consistently throughout your app" · `menus.md › Labels`: "use title-style capitalization." · `notifications.md ›
  Content`: "Use title-style capitalization and no ending punctuation." · `privacy.md › Requesting permission`: "Use
  sentence case, avoid passive voice, and include a period at the end."
- Flow words: start "开始 / Get Started", step "继续 / Continue", end "完成 / Done" — same everywhere. `writing.md ›
  Best practices`: "Make it clear when a flow is complete by using language like “Done.”"
- Errors: next to the problem, no blame, say the fix; pattern "无法载入活动 / Unable to load event". No "oops/哎呀".
  `writing.md › Best practices`: "When an error message is necessary, display it as close to the problem as possible,
  avoid blame, and be clear about what someone can do to fix it."
- Empty states: what's missing + one action button. `writing.md › Best practices`: "give them a button or link to do so
  if possible."
- No "my/我的" in titles unless needed, no "we/我们". `writing.md › Best practices`: "**Use possessive pronouns
  sparingly.**" (Existing "我的模板"-type tab names are a deliberate owner choice; new titles follow the rule.)
- Say "轻点/tap", never "点击/click". `writing.md › Best practices`: "not saying “click” for a touch device".
- Keep a zh/en glossary (`TRANSLATION.md`). `writing.md › Getting started`: "Create a list of common terms".

### 3.11 Onboarding and help
- No intro carousel before content; first run goes to the map/home; teach the first quest by doing it.
  `onboarding.md › (intro)`: "design a flow that’s fast, fun, and optional."
- TipKit: `Tips.configure([.displayFrequency(.daily)])`, one tip per feature (≤ 3 actions, 1–2 sentences), event rules,
  `.popoverTip` anchored to the control or inline `TipView`. `offering-help.md › Creating tips`: "If a feature requires
  more than three actions, it’s probably too complicated for a tip." · "Keep your tips to one or two sentences".
- Don't explain standard components. `offering-help.md › Best practices`: "Avoid bloating your help content by
  explaining how standard components or patterns work."
- Skips persist; replay from Settings. `onboarding.md › Best practices`: "If you let people skip the tutorial … don’t
  present it again on subsequent launches".
- Launch screen = plain first-screen chrome, no logo/text. `launching.md › Launch screens`: "Avoid including text on
  your launch screen".

### 3.12 Feedback, loading, progress
- Show layout immediately; skeleton with `.redacted`. `loading.md › Best practices`: "Show something as soon as possible."
- Determinate when known (`ProgressView(value:)`), indeterminate otherwise; no bare "加载中…". `progress-indicators.md ›
  Best practices`: "When possible, use a determinate progress indicator." · "Avoid vague terms like loading or
  authenticating because they seldom add value."
- Buttons doing work show a spinner + changed label ("提交中…"). `buttons.md › Mobile (iOS, iPadOS)`: "Configure a
  button to display an activity indicator when you need to provide feedback about an action that doesn’t instantly
  complete."
- Pull to refresh via `.refreshable`, no hint text. `progress-indicators.md › Refresh content controls`: "If you do
  include a title, don’t use it to explain how to perform a refresh."
- Success is mostly silent; failures are shown. `feedback.md › Best practices`: "because people typically expect their
  action or task to succeed, they only need to know when it doesn’t."
- Confirm only unexpected, irreversible loss (leave club, cancel ticket, end run). `feedback.md › Best practices`: "Warn
  people when they initiate a task that can cause data loss that’s unexpected and irreversible."

### 3.13 Search
- Global search = `Tab(role: .search)`; local search = `.searchable` on the list (bottom placement default, drawer under
  the title where Telegram-style). `search-fields.md › Search in a toolbar`: "Place search at the bottom if there’s room."
- Live results, suggestions, scopes defaulting to "全部/All", clearable history. `search-fields.md › Scope bars and
  tokens`: "Default to a broader scope and let people refine it as they need." · `searching.md › Best practices`: "If you
  do show search history, provide a way for people to clear it if they want."
- Index clubs/places/games in Spotlight (`CSSearchableItem`). `searching.md › Systemwide search`.

### 3.14 Maps
- MapKit `Map`, interactive; markers tinted to brand, monogram ≤ 3 chars; clusters when zoomed out; selected marker
  distinct. `maps.md › Best practices`: "**In general, make your map interactive.**" · `maps.md › Custom information`:
  "keep it to two to three characters in length for readability."
- Never permanently cover the Apple logo / legal link; keep it 10 pt above the lowest sheet detent. `maps.md › Best
  practices`: "place the Apple logo and legal link 10 points above the lowest resting position of the card."
- Muted emphasis when overlays are dense; camera bounds to the play area. `maps.md › Indoor maps`: "**Limit scrolling
  outside of your venue.**"
- Map controls on glass with enough contrast. `maps.md › Custom information`: "**Make sure there’s enough contrast
  between custom controls and the map.**"
- Navigation inside a game (Apple-Maps-style, dark map) uses the same `Map` with `.mapStyle(.standard(…))` in dark
  appearance — not a raster image. Fog/Monopoly game renderers are content and may be custom, but their chrome follows
  this file.

### 3.15 Charts
- Swift Charts only; chart only when there's an insight, else a list. `charting-data.md › (intro)`: "consider offering
  the data in other ways, such as in a list or table".
- Headline summary above each chart; muted axes; fixed 0–100 % for completion; shapes + colour per series; per-mark
  `accessibilityLabel` with spelled-out units. `charts.md › Descriptive content`: "Summarize the main message of your
  chart". · `charts.md › Enhancing the accessibility of a chart`: "spelling out “60 minutes” or “60 meters” is clearer
  than using the abbreviation “60m.”"
- Scrub with `.chartXSelection` as an extra, never required. `charts.md › Best practices`: "don’t require interaction to
  reveal critical information."

### 3.16 Live Activities / Dynamic Island (active play)
- One activity per session; compact leading = stop n/8, trailing = timer (`Text(timerInterval:)`); minimal = timer;
  expanded = next stop, distance, team n/4, one `Button(intent:)` max; Lock Screen 14 pt margins, ≥ medium weight.
  `live-activities.md › Best practices`: "Use large, heavier-weight text — a medium weight or higher." · `live-activities.md
  › Lock Screen presentation`: "The standard layout margin for Live Activities on the Lock Screen is 14 points." ·
  `live-activities.md › Offering interactivity`: "prefer limiting it to a single element".
- Compact/minimal fit a 28 pt circle; `ContainerRelativeShape` corners; animations ≤ 2 s; `.numericText` for counts.
  `live-activities.md › Adding transitions and animating content updates`: "Live Activities use system and custom
  animations with a maximum duration of two seconds."
- Tap opens the session (`widgetURL`); privacy: no exact team positions on the Lock Screen. `live-activities.md › Best
  practices`: "display an innocuous summary".
- End with dismissal 15–30 min; in-app toggle to stop; App Shortcut starts it; don't double with pushes.
  `live-activities.md › Starting, updating, and ending a Live Activity`: "don’t use push notifications alongside Live
  Activities for the same updates."
- No in-app UI pointing at the island. `live-activities.md › Best practices`: "Don’t add elements to your app that draw
  attention to the Dynamic Island."

### 3.17 Widgets, App Shortcuts, controls
- Widgets: passport progress, next event, streak; data not icon; per-size layouts; 16 pt margins; ≥ 11 pt text; system
  text styles; `containerBackground(for: .widget)`; last-updated text; light/dark/clear/tinted tested; real-time → Live
  Activity. `widgets.md › Choosing margins and padding`: "Use the standard margin width for widgets — 16 points for most
  widgets" · `widgets.md › Mobile (iOS, iPadOS)`: "Widgets don’t show real-time information."
- No widget-looking cards inside the app. `widgets.md › Best practices`: "Avoid mirroring your widget’s appearance within
  your app."
- App Shortcuts (≤ 10): start session, show ticket, open passport; `.applicationName` in each phrase; SF Symbol each.
  `app-shortcuts.md › (intro)`: "Each app can include up to 10 App Shortcuts."
- Control Center control: "开始游玩/Start play" launching the Live Activity. `controls.md › Best practices`: "launching a
  Live Activity from a control creates an easy and seamless experience".

### 3.18 Notifications
- Ask at first relevant moment (first invite sent/received, first booking). `managing-notifications.md › (intro)`: "You
  need to get permission before sending any notification."
- Interruption levels: passive for recommendations, active for invites/messages, time-sensitive only for a session
  starting within the hour; never time-sensitive marketing; marketing needs separate opt-in.
  `managing-notifications.md › Best practices`: "make sure the notification is about an event that’s happening now or
  will happen within an hour."
- Content: Title Case title, sentence body, no app name, ≤ 4 actions, no "Open" action, nothing sensitive.
  `notifications.md › Notification actions`: "Avoid providing an action that merely opens your app."
- Tapping a notification lands on the item *inside its context* (push the list, then present the sheet) (R14).
- In-app notification settings screen. `managing-notifications.md › Sending marketing notifications`: "Make sure people
  can manage their notification settings within your app."

### 3.19 Permissions and privacy
- System alert at first use; purpose strings are one active, specific sentence ending in a period (zh + en).
  `privacy.md › Requesting permission`: "Ideally, wait to request permission until people actually use an app feature
  that requires access."
- Pre-alert screen only if essential: one button "继续/Continue", no close, never "允许/Allow". `privacy.md › Pre-alert
  screens, windows, or views`: "**Include only one button and make it clear that it opens the system alert.**"
- One-off location: `LocationButton`. Secrets in Keychain. `privacy.md › Protecting data`: "**Store sensitive
  information in a keychain.**"
- Account deletion in Settings. `managing-accounts.md › Deleting accounts`: "you must also help them delete it, not just
  deactivate it."

### 3.20 Sign in with Apple, Apple Pay, IAP
- Delay sign-in to join / purchase / publish; browsing works signed out. `managing-accounts.md › Best practices`:
  "Delay sign-in for as long as possible."
- `SignInWithAppleButton` no smaller than other sign-in options, above the fold, `.white` style on dark, ≥ 140×30 pt
  (44 pt tall recommended), no password, accept relay email. `sign-in-with-apple.md › Displaying buttons`:
  "**Prominently display a Sign in with Apple button.**"
- Digital goods (platform pass 通行证, unlocks) → StoreKit (`ProductView`/`StoreView`), default confirmation sheet,
  price + period shown, Restore + Terms/Privacy links, refund reachable. iOS v1: pass off (memory: platform-pass); later
  non-renewing. `apple-in-app-purchase.md › Best practices`: "**Use the default confirmation sheet.**"
- Real-world tickets/goods → `PayWithApplePayButton` first and largest, never greyed out, ≥ 100×30 pt (140 for typed),
  no custom spinners over the payment sheet; "Apple Pay" never translated. `apple-pay.md › Offering Apple Pay`: "**Don’t
  hide an Apple Pay button or make it appear unavailable.**"
- No paywall at first launch. `apple-in-app-purchase.md › Best practices`: "**Let people experience your app before
  making a purchase.**"

### 3.21 AR, NFC, App Clips
- AR: entry only on supported devices, `ARCoachingOverlayView`, full-screen with minimal translucent HUD, Reset control,
  no jargon. `augmented-reality.md › Providing coaching`: "Consider using the built-in coaching view".
- NFC: system scan sheet, copy "将 iPhone 靠近… / Hold your iPhone near…", never "NFC/tag"; keep an in-app Scan button.
  `nfc.md › In-app tag reading`: "Use terms like *scan* and *hold near* instead of *tap* and *touch*".
- App Clips: native only, no tab bar, open on the scanned stop, account after the task. `app-clips.md › Designing your
  App Clip`: "App Clips don’t need tab bars, complex navigation, or settings."

### 3.22 Accessibility
- Targets 44×44 pt (28 pt absolute minimum); 12 pt spacing around bezelled controls, 24 pt around unbezelled.
  `accessibility.md › Mobility`: "In general, it works well to add about 12 points of padding around elements that
  include a bezel."
- Contrast (WCAG AA used by Accessibility Inspector): text ≤ 17 pt 4.5:1; ≥ 18 pt or bold 3:1; custom colours target
  7:1; checked in the fixed scheme of each side (player dark, merchant light), with Increase Contrast. `accessibility.md › Vision`: "If your app supports Dark Mode,
  make sure to check the minimum contrast in both light and dark appearances."
- VoiceOver: labels on icon-only controls, `accessibilityElement(children: .combine)` on cards with a summary label,
  `.accessibilityAddTraits(.isHeader)` on section titles, `accessibilityValue` on progress, custom actions for swipe /
  hold, announcements for banners. `icons.md › Best practices`: "**Provide alternative text labels for custom interface
  icons.**"
- Reduce Transparency: custom glass/blur fall back to opaque `.background`; Increase Contrast: borders and stronger fills
  (`@Environment(\.accessibilityReduceTransparency)`, `\.colorSchemeContrast`). `dark-mode.md › Best practices`: test
  "in Dark Mode with Increase Contrast and Reduce Transparency turned on (both separately and together)".
- Prefer explicit dismissal; auto-dismissing banners carry nothing critical. `accessibility.md › Cognitive`: "Prefer
  dismissing views with an explicit action."
- Image views are not interactive; wrap in `Button`. `image-views.md › Best practices`: "configure a system-provided
  button to display the image instead of adding button behaviors to an image view."

---

## 4. Per-screen review checklist (every PR, every touched screen)

Answer each with Y / N / n.a. Any N on items marked ★ blocks merge.

**Structure**
1. ★ Pushed pages keep the system navigation bar and back; no `chevron.left` button, no bottom back / 上一步.
2. ★ Every sheet/cover has Close/Cancel at `.cancellationAction` (leading) and, if it commits, Done at `.confirmationAction`.
3. ★ Only one sheet/alert is visible at any time; sheet-to-sheet goes through dismiss-then-present.
4. ★ The tab bar is the system `TabView`, visible on pushes; no actions in tabs.
5. Tab roots use large titles; titles < 15 chars and name the screen/task.
6. Presentation kit (A–F) is the right one for the job (§3.3) and resizable sheets show the grabber.
7. ★ No custom header bar, dock, segmented tab strip, share panel, chip row with `.onTapGesture`, toast-per-screen, or
   hand-drawn progress where §2 names a system component.

**Glass and colour**
8. ★ No `.glassEffect` in scrolling content / cards / rows; no fill painted behind bars.
9. ≤ 1 tinted glass control and ≤ 2 prominent buttons per view; primary action uses the system prominent style.
10. ★ No hard-coded colours outside token files; text uses `.primary/.secondary/.tertiary`.
11. Status is shown with a symbol or word as well as colour.

**Type and layout**
12. ★ No `.system(size:)`, no fixed text heights; custom fonts use `relativeTo:`.
13. ★ Screen works at AX5 (no clipping, no overlap, rows stack, grids drop columns) and at xSmall.
14. No `GeometryReader` / `UIScreen.main` for ordinary layout; no hand-positioned full-screen `ZStack`.
15. Spacing tokens: 20 pt margins on scroll content, 28–32 pt section gaps, rows grow with text.
16. One focal element; ≤ 2 text sizes per card.

**Interaction and feedback**
17. ★ Every tappable element is a `Button`/`NavigationLink`/`Menu`, ≥ 44×44 pt, with a press state.
18. Every entity (club, person, stop, merchant, ticket) is tappable to its detail; cards/rows have context menus.
19. Swipe and hold gestures have a visible equivalent.
20. Loading shows layout + skeleton; empty/error use `ContentUnavailableView` with an action; no blocking spinners.
21. Haptics follow the vocabulary (§3.9); no UI sounds; no haptic without a visual change.
22. Motion is a system transition or a short interruptible spring; Reduce Motion path verified.
23. Context is preserved: back from any entry point (incl. notifications, deep links) returns to the expected place.

**Copy**
24. ★ No explanatory paragraphs, no 原型/演示/模拟, no developer words; ≤ 1 secondary line per section.
25. Buttons are verbs; capitalisation per §3.10; errors say what to do; "轻点" not "点击".
26. zh and en both fit without truncation at default and AX sizes.

**System surfaces**
27. Permissions requested at first use with specific purpose strings; no pre-alert unless essential.
28. Share = `ShareLink`; payments = `PayWithApplePayButton` / StoreKit; sign-in = `SignInWithAppleButton`.
29. Maps keep the Apple logo/legal link visible; markers are MapKit markers.
30. First-use guidance is TipKit, not text.

**Accessibility**
31. ★ VoiceOver: every control labelled, cards combined with a summary, headers marked, focus order logical.
32. Contrast ≥ 4.5:1 (≤ 17 pt) / 3:1 (≥ 18 pt or bold) in the side's fixed scheme (player dark, merchant light) and with Increase Contrast.
33. Reduce Transparency and Increase Contrast verified on any custom glass/material.

**Evidence required in the PR description** (attach, do not link to local paths)
- Simulator screenshots (iPhone 17, 402×874): the side's fixed scheme (player dark / merchant light) × zh + en at default size = 2 per screen, plus 1 with the simulator set to the *other* system appearance to prove the page does not change; plus 1 at
  **AX5** (Settings › Accessibility › Larger Text max, or `xcrun simctl ui <udid> content_size accessibility-extra-extra-extra-large`)
  in zh, and 1 at **xSmall** in en.
- One screen recording per transition introduced or changed (push, sheet open/close incl. swipe-dismiss, zoom, detent
  change), plus the same with Reduce Motion on (`xcrun simctl … ` or Settings) when custom motion exists.
- VoiceOver pass notes: element order as read, any unlabeled element, rotor headings present — 5–10 lines per screen
  (Accessibility Inspector audit output acceptable).
- Increase Contrast + Reduce Transparency screenshot for screens with custom materials/glass.
- `check_native_rules.py --baseline` output (§5) showing PASS, with any new `// native-ok:` exemptions listed and justified.
- The reference used (Mobbin link / Telegram / NRC / Strava / owner component site) for any new pattern.

---

## 5. Automated contract check — `check_native_rules.py`

`~/chein-lanes/briefs/check_native_rules.py` (Python 3, standard library). Scans `.swift` files, prints JSON (or a
table with `--text`), lists `file:line` per rule, and ratchets against a baseline.

```
python3 ~/chein-lanes/briefs/check_native_rules.py CheinUI/Sources App --text
python3 ~/chein-lanes/briefs/check_native_rules.py CheinUI/Sources App --baseline ~/chein-lanes/briefs/native-rules-baseline.json   # exit 1 if any count rose
python3 ~/chein-lanes/briefs/check_native_rules.py CheinUI/Sources App --write-baseline ~/chein-lanes/briefs/native-rules-baseline.json  # after a cleanup PR lowers counts
```
Exemption: `// native-ok: <reason>` on the line or the line above (counted under `exemptions`, must be justified in the
PR). Colour definitions are allowed in paths containing `/CheinDesign/`, `/DesignSystem/`, `/Theme/`, `Tokens`,
`Palette` (override with `--token-path`). The check is heuristic: a hit is a lead to open, a miss is not a pass — the
§4 checklist still applies.

| Key | Rule | What it matches |
|---|---|---|
| `fixed_font_size` | R4 | `.system(size:`, `Font.system(size:`, `UIFont.systemFont(ofSize:`, `.custom(_, size:)` without `relativeTo:` |
| `hidden_nav_bar` | R1 | `.navigationBarHidden(true)`, `.toolbar(.hidden, for: .navigationBar)`, `.toolbarVisibility(.hidden, for: .navigationBar)` |
| `back_button_hidden` | R1 | `.navigationBarBackButtonHidden(true)` |
| `hand_close_button` | R3 | `"xmark"`/`"xmark.circle(.fill)"` inside a button (incl. kit `…Button(systemName:)`) that is not inside `.toolbar`/`ToolbarItem`, near close/dismiss/cancel/clear intent |
| `custom_back_button` | R1 | `chevron.left`/`chevron.backward`/`arrow.left` inside a button near back/dismiss/pop/leave intent (calendar "previous month" is not flagged) |
| `geometry_reader` | R6 | every `GeometryReader` |
| `glass_in_content` | R5 | `.glassEffect(` whose enclosing blocks include `List`/`ScrollView`/`Lazy*`/`ForEach`/`Section`/`Grid` and not a toolbar |
| `tap_gesture_not_button` | R12 | `.onTapGesture` with no `.accessibilityAddTraits(.isButton)` / `accessibilityAction` / `accessibilityHidden(true)` within ±8 lines |
| `hardcoded_color` | R7 | `Color(red:`, `Color(.sRGB, red:`, `Color(.displayP3, red:`, `Color(0x…`, `hex:/rgb: 0xRRGGBB`, `UIColor(red:`, `"#RRGGBB"`, `Color(hex:` outside token paths |
| `fixed_text_height` | R4 | `.frame(… height: <number> …)` whose modifier chain starts at `Text`/`Label`/`TextField`/`SecureField`/`TextEditor` |
| `ui_sound` | R11 | `AudioServicesPlaySystemSound`, `AVAudioPlayer`, `SystemSoundID` (exempt real media playback with `native-ok`) |
| `screen_bounds` | R6 | `UIScreen.main` |
| adoption (not ratcheted) | — | `zstack`, `glass_effect_total`, `glass_button_style`, `zoom_transition`, `tipkit`, `sensory_feedback`, `swift_charts`, `content_unavailable`, `toolbar_placements`, `dynamic_type_scaled` |

### 5.1 Current counts — `~/chein-int-qa` @ `fc8840951` (qa/parity-1219), 12-19

2,551 Swift files (`CheinUI/Sources` + `App`). Baseline written to `~/chein-lanes/briefs/native-rules-baseline.json`.

| Violation (ratcheted) | Total | CheinUI/Sources | App | Worst files |
|---|---:|---:|---:|---|
| `fixed_font_size` | 82 | 46 | 36 | L19TurnNav (7), CYCollectible (5), CYShareCard (5) |
| `hidden_nav_bar` | 16 | 12 | 4 | ClubDetail (2), Catalog, ClubRest |
| `back_button_hidden` | 9 | 8 | 1 | L13 Screen, L17 Chrome, L03Chrome |
| `hand_close_button` | 79 | 47 | 32 | L19Chrome (3), Chrome (2), ReportPages (2) |
| `custom_back_button` | 16 | 4 | 12 | D6Fixtures (2), CYScreenStyle (2), RoamSessionView |
| `geometry_reader` | 396 | 266 | 130 | L01 Widgets (11), Arrive (6), ImpactSafety (6) |
| `glass_in_content` | 0 | 0 | 0 | — (only 1 glass use in the whole app) |
| `tap_gesture_not_button` | 82 | 48 | 34 | L13 TicketViews (7), L01PostFeed (4), L02MCKit (2) |
| `hardcoded_color` | 101 | 63 | 38 | L06 People (8), L01Channel (6), ChatParts (6) |
| `fixed_text_height` | 41 | 13 | 28 | L19Xmas (4), TopicEditorScreen (2), CheinPressStyle (2) |
| `ui_sound` | 13 | 0 | 13 | NativePlatformAdapters (6), OwnMediaAudioPreviewDevice (4), IMVoiceDevice (3) — mostly media; review and exempt |
| `screen_bounds` | 3 | 0 | 3 | ClubGroupCodePresentation (3) |
| **Total** | **838** | | | |

| Adoption / context | Count | Target direction |
|---|---:|---|
| `zstack` | 1,324 | down |
| `glass_effect_total` | 1 | up, only on functional controls |
| `glass_button_style` (`.glass`/`.glassProminent`) | 0 | up |
| `zoom_transition` | 2 | up (every card → detail) |
| `tipkit` | 0 | up (replace explanatory text) |
| `sensory_feedback` | 270 | steady, vocabulary-correct |
| `swift_charts` | 5 | up where stats exist |
| `content_unavailable` | 606 | up |
| `toolbar_placements` | 669 | up |
| `dynamic_type_scaled` (`@ScaledMetric`/`relativeTo:`) | 515 | up |

(Brief-quoted figures — 1,331 ZStack, 73 fixed fonts, 2 glassEffect, 9 zoom — came from a different grep; this
checker also counts `UIFont.systemFont(ofSize:)` / non-relative custom fonts, excludes comments, and matches only
`.navigationTransition(.zoom`.)

### 5.2 Ratchet policy
- CI / every lane runs the baseline check; exit 1 = PR blocked.
- A PR that lowers counts must re-write the baseline in the same PR so the floor moves down.
- New screens must contribute **zero** ratcheted hits (no exemptions without owner-visible justification).

---

## 6. Owner rules carried forward (unchanged intent, native implementation)

| Owner rule | Native implementation |
|---|---|
| Labels, not explanations | R9, §3.10; TipKit for first use |
| NRC / Strava-level spacing | §3.4 / §3.7 tokens; one focal element; big `monospacedDigit` numbers |
| Close in one consistent place | `.cancellationAction` (leading) on every sheet and cover (R3) |
| Back always top-left, never at the bottom | System back (R1) |
| Invitations as sheets/cards | Kit C/D sheet; content = avatar, `LabeledContent` rows, quote; primary "加入" prominent, "婉拒" plain |
| Entities tappable, never lose context | R14 |
| No UI sounds — haptics only | R11, §3.9; checker `ui_sound` |
| White primary buttons | Accent token (white in dark) on the system prominent style (R8) |
| Components patterned on affectui / boardui / kobra / uiarc / evilcharts / transitions.dev / beui / bencho | Borrow layout, detail and motion only; build with the §2 components (DESIGN-STANDARD §7 catalog still lists which pattern each part comes from) |
| Copy the mini-program structure, data and words | Prototype/MP = content and flow; platform = component and behaviour (principle at top) |
| New pages: HTML review first | Unchanged; the HTML is reviewed for content/flow/look, then built to this file |
