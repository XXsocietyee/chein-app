#!/usr/bin/env python3
"""ds-consistency r3: ONE design system ratchet (owner rule 2, 2026-11-27). Text scan, not a Swift compiler.

Scans player-facing App/**/*.swift (skips paths with `Merchant`, `Fixture`, `DesignFixtures/`, `Diagnostics`,
and `#Preview { ... }` blocks; comments are ignored) and counts, per file:

  raw font        `.system(size:` (unless the size is an `@ScaledMetric`), `.font(.custom(`, `Font.custom(`,
                  `UIFont.systemFont(ofSize:`  -> use Dynamic Type text styles or `.cyText(_:)`
                  (App/Theme and CYDesignTokens.swift define the scale and are not counted)
  tracking        `.tracking(` / `.kerning(`  -> the system letter spacing only
  root title      a tab-root file (TAB_ROOTS) without `.cyRootHeader(` or `.navigationBarTitleDisplayMode(.large)`
                  (a transparent / hidden bar on a root is caught by `hidden nav`)
  pushed large    `.navigationBarTitleDisplayMode(.large)` outside the tab roots and the design system
                  (pushed pages use the inline title, `cyPageTitle(_:)`)
  title mode      a file that sets navigation titles but never a display mode (no `.navigationBarTitleDisplayMode`,
                  `cyPageTitle`, `cyRootHeader`): a pushed page then inherits the tab root's large title
  hidden nav      `.navigationBarHidden(true)`, `.toolbar(.hidden, for: .navigationBar)`,
                  `.toolbarBackground(.hidden, for: .navigationBar)`, `.navigationBarBackButtonHidden(true)`
                  (custom back buttons / MP custom nav chrome)
  fixed surface   a shared colour token `let x = Color.black` / `.white` (design system included): it ignores
                  light / dark -> CYColor / palette / system colours
  dark backing    `.background(Color.black.opacity(…))` stacked right under a material background (design system
                  included): semantic text on a darkened material is black-on-grey in light mode -> the material alone
  custom back     `CYNavBar(` / `CYBareBackButton(` / `CYHeroBackButton(` outside App/DesignSystem
                  (use the system bar; `cyGuardedBack(when:onBack:)` for an unsaved-changes exit)
  button style    a page-level `struct …: ButtonStyle` outside App/DesignSystem, or `.buttonStyle(.questifyPrimary)`
                  (one button system: `.borderedProminent` / `.bordered` / `.borderless` or the CY styles)
  popup scrim     `Color.black.opacity(0.2…0.8).ignoresSafeArea(` outside App/DesignSystem: an MP popup copied as a
                  dimmed overlay (use `.sheet` + `.presentationDetents`)
  raw colour      `Color(red:` / `UIColor(red:` / `Color(hex:` / `"#RRGGBB"` / `0xRRGGBB` outside App/DesignSystem
                  and App/Theme  -> semantic system colours or the CY palette
  list style      `.listStyle(...)` other than `.insetGrouped` (190 sibling pages use `.insetGrouped`; a `.plain` /
                  `.grouped` / `.inset` / `.sidebar` page next to them is a list-style mix)
  custom sheet    an MP popup / half-screen built by hand instead of `.sheet` + `.presentationDetents`, outside
                  App/DesignSystem: `.accessibilityAddTraits(.isModal)` (hand-made modal), a dimmed
                  `CYColor.bgOverlay` / `Color.black.opacity(…)` scrim with `.ignoresSafeArea()` + `.onTapGesture`,
                  or a drawn sheet grabber `Capsule()…frame(width: 3x–4x, height: 4–6)`
  custom tabs     a hand-made tab bar / segment row outside App/DesignSystem: `ForEach` over tabs / segments whose
                  rows are `Button`s compared against the selection (use `Picker` + `.cyAdaptiveSegmented()` or
                  `CYTabs`), or the design-kit bottom bars `CYNightTabBar(` / `CYDomainTabBar(` used in place of the
                  system `TabView` (App/QuestifyApp.swift)
  font design     `design: .rounded` / `.serif` or `.fontDesign(.rounded / .serif)` outside App/DesignSystem and
                  App/Theme: a per-page numeral / heading face (stat numbers use `.cyText(.dataXL)`, the one rounded
                  data style; `.monospaced` code editors are fine)
  custom search   a hand-drawn search field outside App/DesignSystem: an `Image(systemName: "magnifyingglass")`
                  followed within 3 lines by a `TextField(` (use `.searchable` on the page, or `CYFormSearchRow` for a
                  filter that is one row of a Form / List section)
  text on art     a generated cover `CYCoverArt(` used as the `.background` of a view outside App/DesignSystem
                  (a title / text laid on busy procedural art): put the cover above the text as the hero
                  illustration (`CYHeroHeader { Cloud07Cover(...) }`) and keep text on system backgrounds
  raw segmented   `.pickerStyle(.segmented)` outside App/DesignSystem: 85 sibling pickers use `.cyAdaptiveSegmented()`
                  (segmented while every title fits, the system menu for long English titles / accessibility sizes),
                  so a bare segmented picker truncates where its siblings do not
  leading action  a `ShareLink(` / replay action inside a `.topBarLeading` / `.navigationBarLeading` toolbar item
                  outside App/DesignSystem: the leading slot is Back / Cancel / Close only; share, save and replay
                  sit trailing (`.primaryAction`) next to the one Done (P16)
  done leading    a `Button("….done")` in a `.cancellationAction` / leading toolbar item with no
                  `.confirmationAction` within 8 lines (a sheet whose only dismiss is Done): 30 sibling sheets put
                  Done trailing (`.confirmationAction`); leading is Cancel / Close
  raw radius      a literal non-zero `cornerRadius: N` outside App/DesignSystem and App/Theme: 94 player call sites
                  used 13 different radii (2–48 pt) next to the one scale. Use `CYRadius.inner` / `.sm` (8: thumbnails
                  inside a card, chips, icon tiles), `.card` (12), `.bubble` (18: Messages-style bubbles / composer),
                  `.hero` (20), `.sheet` (24); procedural art drawn to its own frame goes in "allowed"
  line spacing    a literal `.lineSpacing(N)` outside App/DesignSystem and App/Theme: 7 reading paragraphs set
                  3/4/5/6/8 pt by hand, fixed points that do not scale with Dynamic Type and override the one
                  reading leading `.cyText(.body)` already applies (CYTypeSpec lineHeight 1.6, scaled)
  status capsule  a hand-drawn soft-tint status chip outside App/DesignSystem and App/Theme: a `Capsule` filled with a
                  colour at opacity 0.05–0.29 (`Capsule().fill(x.opacity(0.15))`, `.background(x.opacity(0.12), in:
                  Capsule())`, also split over lines: `.background(` / `Capsule()` / `.fill(x.opacity(0.16))`).
                  Native r2 status words have no capsule chrome: use `CYStatusChip(_:tone:)` (footnote
                  `Label`, system tone colour) like its 249 call sites
  silent spinner  a bare `ProgressView()` stretched as the page / section loader (`.frame(maxWidth: .infinity` on the
                  same or the next line) outside App/DesignSystem: P10 "say what's happening in words, never a spinner alone".
                  Use `CYLoadingState(_:messageIdentifier:)` (system `ProgressView` with the MP loading words)
  page spinner    a labelled `ProgressView { Text(k) }` / `ProgressView("k")` / `CYLoadingState(...)` used as the
                  page or first-load loader (`.frame(maxWidth: .infinity` / `.listRowBackground(Color.clear)` on the
                  same or next line, a `case .loading:` / `Section {` / `isLoading` line before it) outside
                  App/DesignSystem: P42 (11-28) "a list or feed page loads with redacted placeholder rows, not a
                  spinner". Use `CYSkeleton(variant:label:)` with `.listRowBackground(Color.clear)` (k60-states r3).
                  Load-more / refresh / busy / submit indicators (P10) are not page loaders and are exempt.
                  Also a host / entry view whose loading branch is only a bare spinner (`} else { ProgressView() }`,
                  F18); a spinner swapped into a button label is a busy state and is exempt. The `else` branch right after
                  a `CYSkeleton` first-load branch (skeleton within 6 lines above or below, an `else` between) is the inline
                  reload over loaded rows (P10), exempt.
                  Also the row form `HStack { ProgressView(); Text("k.loading") }` right after a `case .loading:` /
                  `Section {` / `isLoading` line (F20).
  busy swap       a button label that swaps its title for a bare `ProgressView()` while the action runs
                  (`if busy { ProgressView() } else { Text(title) }`): the button shrinks, the words vanish (P10).
                  Use `CYBusyLabel(busy:) { title }` (small system spinner before the kept title). A toolbar
                  confirmation item that becomes a spinner (`ToolbarItem` within 4 lines) is the system idiom, allowed
  hand divider    a hand-drawn hairline outside App/DesignSystem and App/Theme: `Rectangle().fill(colour).frame(height:
                  0.5 / 1)` (or `Rectangle().frame(height: 1)`). 98 call sites use the system `Divider()` (right
                  thickness on every display scale, follows the separator colour in light and dark): use it.
                  Vertical timeline connectors (`frame(width:)`) and clear spacers are not dividers
  all caps        `.textCase(.uppercase)` anywhere in App/ (design system included): one text case on every player
                  surface, sentence case in English like the system's own headers and the run-16 eyebrows; the
                  en string carries its own capitals (zh is unaffected either way)
  grid link       a `NavigationLink` as a cell of a `LazyVGrid` / `LazyHGrid` / `Grid` whose nearest container is a
                  `List` (outside App/DesignSystem): List draws its disclosure chevron beside every link in the row,
                  so stray chevrons sit between the grid's tiles. Make the cell a `Button` that sets the selection of
                  one `.navigationDestination(item:)` (grids in a `ScrollView` are fine)
  refresh no pull a toolbar refresh button (`"arrow.clockwise"` inside a `.toolbar` / `ToolbarItem`) in a file with a
                  `List` / `Form` / `ScrollView` and no `.refreshable`: 24 sibling pages pair the button with
                  pull-to-refresh (the MP `onPullDownRefresh`); add `.refreshable { await load() }` on the scroll
  manual paging   a `Button` whose title is a "Load more" / "Load earlier" / "Show more" key (en value in
                  Resources/Localizable.xcstrings) with no `.onAppear` / `.task` beside it (ADA 11-28 §3 Refresh /
                  paging): the MP pages on `onReachBottom`; use `CYLoadMoreRow(key) { … }` (loads when it scrolls in,
                  the button stays for VoiceOver), or add the `.onAppear` auto-load like Square / Home feed
  section spacing a numeric `.listSectionSpacing(…)` outside App/DesignSystem and App/Theme: `CYScreenStyle` gives every
                  player list 24 pt between sections (`CYSpacing.xxl`); three pages re-set 16 / 20 / 20 by hand. Drop
                  it to inherit the one spacing; `.compact` (tab strips / dense detail lists) stays the system value

Build-break guards (module-wide: App/ and Core/ compile into ONE module, so every file is scanned, merchant and
fixtures included; there is no Swift compiler in the lanes' cloud sessions):
  duplicate type   the same top-level `struct` / `class` / `enum` / `protocol` / `actor` / `typealias` name declared
                   in two files of App/ + Core/ (two lanes each added a `PlayRouteNotice`). `private` / `fileprivate`
                   top-level types only clash inside their own file; declarations in different branches of the same
                   `#if … #else` are not a clash.
  undeclared state inside a SwiftUI `View` struct (its body plus every `extension Name` in the module): a `$name`
                   binding or an assignment `name = …` / `self.name = …` / `name += …` whose name is never declared
                   (`var` / `let` / `inout` / enum `case`) in that type, its extensions or the module's globals
                   (a lane used `governanceMemberCount = $0` without `@State private var governanceMemberCount`).
                   Heuristic text scan: string literals are blanked first.
  effect on clean page  a call to the restored effect kit (OWNER RULE 3, 11-28): `CYBurst(` / `CYConfettiBurst(` /
                  `CYStarBloom(` / `CYFogLayer(` / `CYEdgeGlow(` / `CYCelebrationMoment(` / `CYJoinReward(` /
                  `CYGlassCarousel(` / `CYGlassSliver(` / `CYCarouselBackdrop(` / `CYWeatherScene(`, `.cyFoil(` / `.cyFoilSheen(` /
                  `.cyEdgeGlow(` / `.cyUnlockCelebration(` outside the distinctive surfaces: games, story flow,
                  payment, maps and celebration moments (EFFECT_SURFACE_DIRS / EFFECT_SURFACE_NAME) and the kit files
                  that host them (EFFECT_KIT_FILES). Home, search, lists, settings, Me, wallet, club admin, inbox,
                  forms and details stay clean: remove the call there
  status hue      a `checkmark…` / `exclamationmark…` / `xmark…` glyph with a raw `.green` / `.orange` / `.red`
                  foreground on the same line, outside App/DesignSystem and the effect surfaces: use
                  `CYColor.successText` / `warningText` / `dangerText` (one done / warning / failed hue)
  warning hue     a raw `.orange` foreground (`.foregroundStyle` / `.foregroundColor`) outside App/DesignSystem and the
                  effect surfaces: pending / locked / offline / at-risk glyphs and notes use `CYColor.warningText`
                  (achievement trophies use `CYColor.medalGold`, stars `CYColor.ratingStar`)
  semantic hue    a raw `.green` / `.blue` foreground (glyph or text) outside App/DesignSystem and the effect surfaces:
                  saved / done / claimed uses `CYColor.successText`, upcoming / time / info uses `CYColor.infoText`
                  (all hue kinds also read ternary branches: `.foregroundStyle(ok ? Color.green : .secondary)`)
  card shadow     a `.shadow(` outside the effect surfaces (games, story, pay, maps, celebrations): cards and rows on
                  clean pages carry no drop shadow (native restyle r1 spec §3.3, OWNER RULE 3 "no decoration"); one card
                  = `CYDomainCardModifier` / `.background(.background.secondary, in:)`. Floating chrome (modal dialog,
                  toast, map controls, drag lift) and procedural art keep theirs through an allowed entry with a reason
  shrink words    a `.minimumScaleFactor(` with no number in the 8 lines up to it (count / amount / code / percent /
                  avatar initial), outside the effect surfaces: a label, title or button word on a clean page keeps its
                  Dynamic Type size and wraps or stacks (brief 01:40 "stack, never shrink"). Fixed-size art keeps it
                  through an allowed entry with a reason
  raw accent      `.accentColor` / `Color.accentColor` anywhere in player App/: the one accent is `CYColor.brand`
                  (same system blue today; `.accentColor` follows the nearest `.tint` and would not follow a brand change)
  locked look     `.opacity(` / `.grayscale(` / `.saturation(` driven by a `locked` / `unlocked` flag anywhere in player
                  App/ outside the `cyLockedArt` definition: one locked badge / medal look (ADA "one collection
                  object"); the wall drew it twice (0.30) and the detail at 0.45 in colour -> `.cyLockedArt(locked)`
  avatar fallback a sized `Image(systemName: "person.crop.circle.fill")` (`.resizable()` on it or the 2 lines after) in
                  player App/: a missing face is the MP default `/images/d_profile.png` everywhere
                  (`MPAsset.AvatarDefault.dProfile`, as `MPAvatar` / `CYAvatarView` / square), never a grey glyph
  monogram avatar a person's first letter (`String(name.prefix(1))`) drawn in a `Circle` (same line or the 6 lines
                  around it) in player App/: a person with no photo gets the MP default face (`ClubMPAvatar` /
                  `MPAvatar`, MP im/chat `senderAvatar || d_profile`), never a per-screen letter disc (channel chat
                  "F", channel members; sweep b787844f1 mp-club `d4-channel-chat`) -> pass the avatar URL
  badge art       a procedural `ClubBadgeArt(` outside App/ClubKit/ in player App/: a member's badge / medal is drawn
                  by its own server art through `ObjectBadgeTileArtwork` (MP `image` / `medalImg`, MP default art,
                  `cyLockedArt`), the same tile on the badge wall, Me records, passport and profile medal rows
  device date     `.formatted(date:time:)` / `.formatted(.dateTime)` on a Date without `.locale(` in player App/: the
                  device locale, not the app language; use `LocaleDisplay.time` / `.dayTime` / `.day` (one date shape)
  level text      a hand-built `"Lv\\(` / `"Lv.\\(` string in player App/ outside `CYLevelText`: one level string
                  (ADA audit §3 "Role / level"; the MP writes `Lv.{{level}}` in both languages); profile and Me
                  wrote "Lv.3", attributes / city territory / level-up "Lv3", the level-up line "Level 3"
                  -> `CYLevelText.text(level)` or a `Lv.%lld` catalog key
  state action size  a `ContentUnavailableView` whose `actions:` hold a control and that is not `.controlSize(.large)`
                  (inside its actions: `CYStateActions { … }`, `CYStateActionButton` or on an action; a size on the state view's
                  own chain does not reach the actions and no longer counts, sweep d70797fe2), or an action set to `.regular/.small/.mini`:
                  one state-action size, the shared kit's (`CYStateActionButton`, `CYEmptyState`); inside a List row
                  the default size shrank "Search again" / "Back to map" / "See activities" to mini pills next to
                  the kit's large Retry / Sign in (sweep beb1e5567, mp-states)
  state card      a `ContentUnavailableView` that is a direct row of a `List` / `Form` (not inside a `Section`,
                  `ForEach`, stack or overlay) without `.listRowBackground(...)`: a page-level empty / error /
                  signed-out state is drawn on the page (badges error, messages signed-out, no posts) and never in
                  a white row card (ticket wallet error / guest, official routes empty; sweep 7261f0bc4, mp-states)
                  -> `.listRowBackground(Color.clear)`; a state inside a `Section` keeps the row card
  section failure a hand-made section-level load failure outside App/DesignSystem: a `Label` with the
                  `exclamationmark.triangle` / `.circle` glyph followed within 7 lines by a retry `Button` (key or
                  copy with retry / 重试), not inside a `ContentUnavailableView`. 首页 rails, club stats, 我的 card,
                  team board, invoice, carry picker and roster drew it in six looks (triangle vs circle, secondary vs
                  red, footnote / subheadline / headline, bordered / borderless / plain, row vs stacked; run 68).
                  Run 69: also `Label(..., systemImage:)` and the offline glyphs `wifi.slash` / `wifi.exclamationmark`
                  -> `CYSectionFailure { message } actions: { Button(...) }` (App/DesignSystem/CYSharedStates.swift);
                  offline = `CYSectionFailure(offline: true)` (secondary wifi.slash, the kit offline look)
  loading card    the same for a page-level loading row: `ProgressView` (not `ProgressView(value:`) /
                  `CYLoadingState` / `CYLoadingStateView` as a direct `List` / `Form` row without
                  `.listRowBackground(...)`; a `ProgressView` counts only when centred as the page's loader
                  (`.frame(maxWidth: .infinity)`), a bare inline status spinner among Form rows does not (ticket wallet loading sat in a white card while its error / guest
                  states sit on the page, run 63) -> `.listRowBackground(Color.clear)`
  accent hue      a raw `.purple` / `.pink` / `.yellow` / `.teal` / `.indigo` / `.mint` / `.cyan` / `.brown`
                  foreground outside App/DesignSystem and the effect surfaces: a second accent next to the one
                  brand voice (OWNER RULE 3). Use `CYColor.brand`, a semantic token, `ratingStar` or the medal tiers
  error text hue  styled text (a `.font(...)` on the same line or within 3 lines above) drawn in a raw `.red`
                  foreground, outside App/DesignSystem and the effect surfaces: inline error / failure / validation
                  copy uses `CYColor.dangerText` (destructive buttons keep `role: .destructive` / system red)
  retry word      one word for the one retry action (ds-consistency run 71): the kit `action.retry` reads 重试 /
                  "Retry" and 64 catalog keys follow it, but 54 keys and a few verbatim `("重试", "Try again")`
                  pairs said "Try again" for the same 重试 button. A catalog entry (`Resources/**/*.xcstrings`,
                  merchant catalogs / keys skipped) whose zh-Hans value is exactly 重试 must read "Retry" in en, and
                  a player Swift line must not pair "重试" with "Try again" -> "Retry" (再试一次 stays "Try again")
  header font     a List/Form `header: { … }` closure outside App/DesignSystem that sets a heading style
                  (`.cyText(.sectionTitle / .cardTitle / .headline / .title…)`, `.font(.headline / .title… /
                  .largeTitle)`, `.bold()`, `.fontWeight(.bold / .semibold …)`): one section shouts next to its
                  system-header siblings. Leave the header text plain (system footnote, secondary); trailing
                  footnote / meta accessories are fine

Baseline: tools/design_consistency_baseline.json
  "allowed":  {file: {kind: reason}}  intentional chrome (game HUDs, full-screen maps, procedural art), never fails;
                                      an allowed kind with no hit left in its file is reported as stale and fails;
                                      a reason starting "unmounted internal screen" fails as soon as the file's
                                      `struct …: View` is called anywhere in App/ outside DesignFixtures / *Fixture*
                                      (mounting it for players means converting its chrome first)
  "baseline": {file: {kind: count}}   debt on this tree; a count above it fails, so new violations fail

  python3 tools/check_design_consistency.py            # check (exit 1 on a new violation)
  python3 tools/check_design_consistency.py --list     # print every current hit
  python3 tools/check_design_consistency.py --update   # lower the baseline to the tree (never raises a count)
  python3 tools/check_design_consistency.py --update --allow-increase   # re-baseline (reviewed only)
"""
import argparse
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
BASELINE = ROOT / 'tools' / 'design_consistency_baseline.json'

RAW_FONT = 'raw font'
TRACKING = 'tracking'
ROOT_TITLE = 'root title'
PUSHED_LARGE = 'pushed large'
HIDDEN_NAV = 'hidden nav'
RAW_COLOUR = 'raw colour'
CUSTOM_BACK = 'custom back'
TITLE_MODE = 'title mode'
BUTTON_STYLE = 'button style'
POPUP_SCRIM = 'popup scrim'
LIST_STYLE = 'list style'
CUSTOM_SHEET = 'custom sheet'
CUSTOM_TABS = 'custom tabs'
FONT_DESIGN = 'font design'
CUSTOM_SEARCH = 'custom search'
TEXT_ON_ART = 'text on art'
RAW_SEGMENTED = 'raw segmented'
RAW_SEGMENTED_PATTERN = re.compile(r'\.pickerStyle\(\s*\.segmented\s*\)')
LEADING_ACTION = 'leading action'
LEADING_PLACEMENT = re.compile(r'placement:\s*\.(?:topBarLeading|navigationBarLeading)\b')
DONE_LEADING = 'done leading'
DONE_LEADING_PLACEMENT = re.compile(r'placement:\s*\.(?:cancellationAction|topBarLeading|navigationBarLeading)\b')
DONE_BUTTON = re.compile(r'Button\((?:String\(localized:\s*LocalizedStringResource\()?"[A-Za-z0-9_.]*\.done"'
                         # also a Done label through a helper / label closure: `Button(loc("x.done"))`,
                         # `Button { … } label: { Text("done", tableName: …) }`, `Button(W8Text.t("完成", "Done"))`
                         r'|Button\([A-Za-z0-9_.]+\("(?:[A-Za-z0-9_.]*\.)?done"'
                         r'|Button\s*\{.*label:\s*\{\s*Text\("(?:[A-Za-z0-9_.]*\.)?done"'
                         r'|Button\([A-Za-z0-9_.]+\("完成",\s*"Done"\)\)')
LEADING_ACTION_CONTENT = re.compile(r'\bShareLink\(|"arrow\.counterclockwise"|"square\.and\.arrow\.up"')
RAW_RADIUS = 'raw radius'
# One radius scale (CYRadius: inner/sm 8, card 12, bubble 18, hero 20, sheet 24): a literal non-zero corner radius.
RAW_RADIUS_PATTERN = re.compile(r'\bcornerRadius:\s*(?!0(?:\.0+)?\b)\d')
LINE_SPACING = 'line spacing'
# One reading leading: `.cyText(.body)` applies it (scaled); a literal `.lineSpacing(N)` is a per-page value.
LINE_SPACING_PATTERN = re.compile(r'\.lineSpacing\(\s*\d')
# Coordinator 11-28: an untyped `{ old, new in … }` condition on a haptic modifier inside a long view body made the
# compiler give up ("unable to type-check this expression in reasonable time") four times in one night. New haptic
# conditions go through a typed ViewModifier or a named static func (`where: Self.rose`, `condition: Self.signedIn`).
UNTYPED_HAPTIC = 'untyped haptic'
UNTYPED_HAPTIC_PATTERN = re.compile(r'\.(?:cyHaptic|sensoryFeedback)\([^)]*\)\s*\{\s*\w+\s*,\s*\w+\s+in\b|\.(?:cyHaptic|sensoryFeedback)\([^{]*(?:where|condition):\s*\{\s*\w+\s*,\s*\w+\s+in\b')
STATUS_CAPSULE = 'status capsule'
# One status word (CYStatusChip, no capsule): a capsule filled with a soft tint (opacity 0.05–0.29) is a per-page chip.
STATUS_CAPSULE_SHAPE = re.compile(r'\bCapsule\s*\(|in:\s*\.capsule\b')
STATUS_CAPSULE_TINT = re.compile(r'\.opacity\(\s*0?\.(?:0[5-9]|[12]\d?)\d*\s*\)')
# Multi-line form: `.background(` on its own line, then `Capsule()` / `.fill(x.opacity(0.16))` on the next two.
STATUS_CAPSULE_OPEN = re.compile(r'\.background\(\s*$')
SILENT_SPINNER = 'silent spinner'
# One loading pattern (P10): a page loader shows its words; `CYLoadingState` is the system ProgressView with a label.
SILENT_SPINNER_PATTERN = re.compile(r'^\s*ProgressView\(\)\s*$')
SILENT_SPINNER_FRAME = re.compile(r'^\s*\.frame\(maxWidth:\s*\.infinity')
SILENT_SPINNER_INLINE = re.compile(r'\bProgressView\(\)\s*\.frame\(maxWidth:\s*\.infinity')
PAGE_SPINNER = 'page spinner'
# P42 (k60-states r3): a page / first-load loader is a skeleton (`CYSkeleton`), not a labelled spinner.
PAGE_SPINNER_LOADER = re.compile(r'\b(?:ProgressView\s*(?:\{|\(\s*(?:"|LocalizedStringKey|Text|verbatim))|CYLoadingState\s*\()')
PAGE_SPINNER_PAGE = re.compile(r'\.listRowBackground\(\s*Color\.clear|\.frame\(maxWidth:\s*\.infinity')
# F22 (k60-states r3 batch 15): a labelled loader as the FIRST row of a `List {` (`List { if busy { ProgressView("topic.loading") }`)
# is the page's first-load state (#415 club settlement, contextual topic / route pickers, participation detail).
PAGE_SPINNER_BEFORE = re.compile(r'case\s+(?:\.idle\s*,\s*)?\.loading\b|^\s*Section\s*\{\s*$|isLoading|\bloading\s*\{|firstLoad|initialLoad'
                                 r'|^\s*List\s*\{\s*$')
PAGE_SPINNER_SECTION = re.compile(r'^\s*Section\s*\{\s*CYLoadingState')
# F17 (k60-states r3): a first-load guard on the SAME line as the loader (`if model.isLoading || model.loadedScope == nil { ProgressView(...) }`).
PAGE_SPINNER_SAME_LINE = re.compile(r'\bif\b[^{]*(?:isLoading|firstLoad|initialLoad|![\w.]*[Ll]oaded\b|loadedScope\s*==\s*nil)[^{]*\{\s*$'
                                    r'|\bcase\s+(?:\.idle\s*,\s*)?\.loading\b[^:]*:\s*$')
# F18 (k60-states r3): a host / entry view whose whole loading branch is a bare spinner (`} else { ProgressView() }`).
PAGE_SPINNER_HOST = re.compile(r'^\s*(?:\}\s*)?else\s*\{\s*ProgressView\(\)(?:\s*\.accessibilityLabel\([^{}]*\))?\s*\}\s*$')
# F20 (k60-states r3 batch 13): the same first-load loader spelled as a row, `HStack { ProgressView(); Text("k.loading") }`,
# right after a `case .loading:` / `Section {` / `isLoading` line (#364 play circle, club story host answer, bundle transfer).
PAGE_SPINNER_HSTACK = re.compile(r'\bHStack\b[^{]*\{\s*(?:ProgressView\(\)|$)')
PAGE_SPINNER_HSTACK_WORDS = re.compile(r'"[\w.]*[Ll]oading[\w.]*"')
PAGE_SPINNER_EXEMPT = re.compile(r'[Mm]ore\b|[Mm]ore[A-Z(."]|[Ee]arlier|[Oo]lder|[Pp]aging|[Nn]extPage|[Rr]efresh|ToolbarItem|'
                                 r'controlSize\(\.(?:small|mini)|[Ss]aving|[Ss]ubmit|[Ss]ending|[Uu]pload|[Qq]uote|[Pp]aying|'
                                 r'[Ww]orking|[Cc]hecking|[Rr]esolving|[Dd]eleting|[Rr]emoving|[Gg]enerating|\.opening\b|[Pp]aginat|AsyncImage|[Ii]mageLoading')
# Run 98: the P42/P10 pair — `if firstLoad { CYSkeleton(...) } else if busy { ProgressView { Text(k) } }` — is correct: the
# skeleton is the page loader and the `else` spinner is the inline reload over loaded rows (P10), not a page spinner.
PAGE_SPINNER_RELOAD_ELSE = re.compile(r'^\s*(?:\}\s*)?else\b')
BUSY_SWAP = 'busy swap'
# One busy-button pattern: `CYBusyLabel` keeps the title beside a small spinner; a label never becomes a bare spinner.
BUSY_SWAP_ONE_LINE = re.compile(r'\{\s*ProgressView\(\)(?:\s*\.controlSize\([^)]*\))?\s*\}\s*else\s*\{')
BUSY_SWAP_ELSE = re.compile(r'^\s*\}\s*else\s*\{')
BUSY_SWAP_BUTTON = re.compile(r'\blabel:|\bButton\b[^{]*\{\s*$|\bButton\s*\{')
BUSY_SWAP_EXEMPT = re.compile(r'\bToolbarItem\b|\bLabeledContent\b')
HAND_DIVIDER = 'hand divider'
# One separator: the system `Divider()`, never a drawn 0.5 / 1 pt rectangle.
HAND_DIVIDER_PATTERN = re.compile(r'\bRectangle\(\)(?:\s*\.fill\((?!\s*\.clear\b)[^)]*(?:\([^)]*\))?[^)]*\))?\s*\.frame\(height:\s*(?:0?\.5|1(?:\.0)?)\s*\)')
ALL_CAPS = 'all caps'
# One text case: sentence case from the strings; no view forces English to ALL CAPS.
ALL_CAPS_PATTERN = re.compile(r'\.textCase\(\s*\.uppercase\s*\)')
GRID_LINK = 'grid link'
GRID_OPEN = re.compile(r'\b(?:Lazy[VH]Grid\(|Grid\s*[({])')
GRID_CONTAINER = re.compile(r'\b(List|ScrollView)\s*[({]')
GRID_HELPER_CALL = re.compile(r'(?<![.\w])([a-z]\w*)\(')
GRID_HELPER_DECL = re.compile(r'\bfunc\s+([a-z]\w*)\s*[(<]')
FIXED_SURFACE = 'fixed surface'
# One appearance: a shared colour token pinned to black / white ignores light / dark (the map panel was a fixed black
# slab under a light map). Tokens resolve through CYColor / the palette / system colours.
FIXED_SURFACE_PATTERN = re.compile(r'^\s*(?:(?:public|internal|private|fileprivate|static)\s+)*let\s+\w+\s*(?::\s*Color\s*)?='
                                   r'\s*(?:Color\.|\.)(?:black|white)\s*$')
DARK_BACKING = 'dark backing'
# A material already adapts to light / dark; a fixed black layer under it turns a light chip grey, so the semantic
# (black in light mode) text on top loses contrast (roam fog chips over the light map).
DARK_BACKING_PATTERN = re.compile(r'\.background\(\s*Color\.black\.opacity\(')
MATERIAL_BACKGROUND = re.compile(r'\.background\(\s*\.(?:ultraThin|thin|regular|thick|ultraThick|bar)Material\b')
LOCALE_MONEY = 'locale money'
# One money label: `LocaleDisplay.money` reads `¥12.00` (narrow symbol, US r2) in every language; run 65 made
# `LocaleDisplay.currencySymbol` (wallet glyph, coop fee prefix) the same narrow `¥`, so English no longer mixes `CN¥`
# (wallet) with `¥` (passes, registration). The wallet's table without a locale, or a literal `¥` drawn as text,
# still skips the shared rule (grouping, two decimals, a non-CNY code).
# Run 22: a price / amount string shown as-is (`Text(verbatim: offer.priceText)`) keeps a server or hand-built `¥` in
# English; show it through `LocaleDisplay.yuanAmounts(in:locale:)` (idempotent) or a locale-aware money helper.
LOCALE_MONEY_PATTERN = re.compile(r'WalletCurrencySymbol\.symbol\((?![^()]*locale:)[^()]*\)|Text\((?:verbatim:\s*)?"[+\-\u2212]?¥'
                                  r'|Text\((?:verbatim:\s*)?[A-Za-z_.]*(?:priceText|amountText|PriceText|AmountText)\)')
REFRESH_NO_PULL = 'refresh no pull'
# One refresh pattern: 24 player pages pair the toolbar `arrow.clockwise` refresh with `.refreshable` on the scroll
# (the MP `onPullDownRefresh`); a page with only the toolbar button cannot be pulled down like its siblings.
REFRESH_GLYPH = re.compile(r'"arrow\.clockwise"')
REFRESH_TOOLBAR = re.compile(r'\bToolbarItem\b|\.toolbar\s*\{')
REFRESH_SCROLL = re.compile(r'\b(?:List|Form)\s*[({]|\bScrollView\b')
RAW_ACCENT = 'raw accent'
# One brand voice (OWNER RULE 3: a single accent `CYColor.brand`; ds-consistency run 55): 106 player sites drew in
# `.accentColor` / `Color.accentColor` beside `CYColor.brand`. Both are system blue today (no AccentColor asset,
# `CYDomainPalette.systemAccent`), but `.accentColor` resolves through the nearest `.tint` and would stay blue if the
# brand colour changes. Every accent reads `CYColor.brand`.
RAW_ACCENT_PATTERN = re.compile(r'(?<![\w.])(?:Color)?\.accentColor\b(?!\s*\()')
LOCKED_LOOK = 'locked look'
# One collection object (ADA audit "collections as one object", OWNER RULE 3 level B; ds-consistency run 56): locked
# badges / medals were dimmed four ways (0.55 tile, 0.55 again on the wall = 0.30, 0.45 in colour on the detail, 0.45
# on the foil medal). Every locked art goes through `cyLockedArt(_:)` (App/DesignSystem/CYCollectible.swift).
LOCKED_LOOK_PATTERN = re.compile(r'\.(?:opacity|grayscale|saturation)\([^)]*\b(?:is)?(?:[uU]n)?[lL]ocked\b[^)]*\?')
LOCKED_LOOK_HOME = 'App/DesignSystem/CYCollectible.swift'
AVATAR_FALLBACK = 'avatar fallback'
# One avatar fallback (ds-consistency run 57): `MPAvatar`, `CYAvatarView`, square and settings show the MP default face
# `/images/d_profile.png` for a missing avatar, while ticket registrants, check-in, chat history, explore face piles and
# the roam NPC drew a grey `person.crop.circle.fill` disc in the same slot. A small Label icon (unsized glyph) is a
# list symbol, not a face, and is not flagged.
AVATAR_GLYPH = re.compile(r'Image\(systemName:\s*"person\.crop\.circle\.fill"\)')
MONOGRAM_AVATAR = 'monogram avatar'
# One avatar (ds-consistency run 64, ADA §3 Avatars "S"/"F" monograms in settings and chat): a letter disc where the MP
# shows `senderAvatar || '/images/d_profile.png'`.
MONOGRAM_CALL = re.compile(r'\.prefix\(1\)')
MONOGRAM_SHAPE = re.compile(r'\bCircle\(\)')
BADGE_ART = 'badge art'
# One collection object (ADA audit §3 "Badge identity": star medal on the wall vs orange hexagon on the profile;
# ds-consistency run 58): the wall, Me records and passport draw a badge / medal with `ObjectBadgeTileArtwork`
# (server art, MP default, `cyLockedArt`), while the profile "My earned medals" rows drew a procedural
# `ClubBadgeArt` hexagon and the profile badge list a tinted SF Symbol for the same `ProfileMedal`. The procedural
# club art stays inside App/ClubKit (club-defined badges without server art).
BADGE_ART_CALL = re.compile(r'(?<![\w.])ClubBadgeArt\(')
BADGE_ART_HOME = 'App/ClubKit/'
DEVICE_DATE = 'device date'
# One date shape in the app language (ADA audit §3 "Dates"; ds-consistency run 59): a `Date.formatted(date:time:)` /
# `.formatted(.dateTime)` without `.locale(` prints in the device locale and its own shape, so a zh UI on an en device
# read "6:20 PM" next to `LocaleDisplay` "18:20" rows (roam finish, check-in, channel progress, poll deadline, offline
# pack). Every display date goes through `LocaleDisplay` (zh MP shape, en localized template) or `Text(date, format:)`.
DEVICE_DATE_CALL = re.compile(r'\.formatted\((?:date:|\.dateTime\b|Date\.FormatStyle\()')
LEVEL_TEXT = 'level text'
# One level string (ADA audit §3 "Role / level", ds-consistency run 60): "Lv.3" (Me, profile, square, club roster)
# next to "Lv3" (attributes, city territory chip, level-up moment) and "Level 3 → 4" (level-up line, en). The MP
# writes `Lv.{{level}}` everywhere; `CYLevelText.text(_:)` (App/DesignSystem/CYPlayerKit.swift) is the one builder.
LEVEL_TEXT_CALL = re.compile(r'"[^"]*\bLv\.?\\\(')
LEVEL_TEXT_HOME = 'App/DesignSystem/CYPlayerKit.swift'
STATE_ACTION_SIZE = 'state action size'
STATE_CARD = 'state card'
# One page-level state look (ds-consistency run 62): direct List / Form rows that are a ContentUnavailableView.
STATE_CARD_CONTAINERS = ('List', 'Form')
STATE_CARD_NESTED = frozenset((
    'Section', 'ForEach', 'DisclosureGroup', 'NavigationLink', 'HStack', 'VStack', 'LazyVStack', 'LazyHStack', 'ZStack',
    'Button', 'Label', 'ScrollView', 'LazyVGrid', 'Grid', 'GridRow', 'overlay', 'background', 'ViewThatFits', 'sheet',
    'toolbar', 'GroupBox', 'Menu', 'popover', 'safeAreaInset', 'fullScreenCover', 'alert', 'confirmationDialog',
    'navigationDestination', 'TabView'))
STATE_VIEW = re.compile(r'\bContentUnavailableView\b(?!\s*\.)')
LOADING_CARD = 'loading card'
SECTION_FAILURE = 'section failure'
RETRY_WORD = 'retry word'
# Run 71: zh 重试 is one action, so one English word ("Retry", the kit `action.retry`).
RETRY_PAIR = re.compile(r'"重试"\s*,\s*"Try again"|"Try again"\s*,\s*"重试"')
# Run 68: one section-level load failure look (`CYSectionFailure`).
FAILURE_GLYPH = re.compile(r'(?:Image\(systemName:|systemImage:)\s*"(?:exclamationmark\.(?:triangle|circle)(?:\.fill)?|'
                           r'wifi\.slash|wifi\.exclamationmark)"')
FAILURE_RETRY = re.compile(r'\bButton\b.*(?:[Rr]etry|重试)')
# Run 67: the page-level loading row follows the run 63 state look (sweep d70797fe2 verified states on the page).
# A determinate `ProgressView(value:` is a meter, not a page state.
LOADING_VIEW = re.compile(r'\b(?:ProgressView|CYLoadingState|CYLoadingStateView)\b(?!\s*\.)(?!\s*\(\s*value\s*:)')
STATE_CONTROL = re.compile(r'\b(?:Button|NavigationLink|ShareLink|Link|Menu|PasteButton|SignInWithAppleButton)\b\s*[({]')
STATE_SMALL = re.compile(r'\.controlSize\(\s*\.(?:regular|small|mini)\s*\)')
STATE_LARGE = '.controlSize(.large)'


def _match_close(text, index, open_ch, close_ch):
    depth = 0
    in_string = False
    while index < len(text):
        ch = text[index]
        if in_string:
            if ch == '\\':
                index += 2
                continue
            if ch == '"':
                in_string = False
        elif ch == '"':
            in_string = True
        elif ch == open_ch:
            depth += 1
        elif ch == close_ch:
            depth -= 1
            if depth == 0:
                return index
        index += 1
    return -1


def state_action_hits(lines):
    """`ContentUnavailableView` trailing `actions:` closures (or an `actions:` argument) with a control, not large."""
    text = ''
    starts = []
    for number, code in lines:
        starts.append((len(text), number))
        text += code + '\n'

    def line_at(pos):
        found = starts[0][1] if starts else 1
        for offset, number in starts:
            if offset > pos:
                break
            found = number
        return found

    def skip(i):
        while i < len(text) and text[i] in ' \t\n':
            i += 1
        return i

    out = []
    for match in STATE_VIEW.finditer(text):
        actions = None
        end = None
        i = skip(match.end())
        if i < len(text) and text[i] == '(':
            j = _match_close(text, i, '(', ')')
            if j < 0:
                continue
            args = text[i:j + 1]
            if 'actions:' in args:
                actions, end = args[args.find('actions:'):], j + 1
            i = skip(j + 1)
        if actions is None and i < len(text) and text[i] == '{':
            label = None
            while True:
                j = _match_close(text, i, '{', '}')
                if j < 0:
                    break
                if label == 'actions':
                    actions = text[i:j + 1]
                end = j + 1
                k = skip(end)
                labelled = re.match(r'(description|actions)\s*:\s*\{', text[k:])
                if not labelled:
                    break
                label = labelled.group(1)
                i = k + labelled.end() - 1
        if actions is None or not STATE_CONTROL.search(actions):
            continue
        # Run 66: `.controlSize(.large)` on the state view's own chain does not count: the system view sets its
        # actions' size itself (the 01:51 sweep still drew mini pills), so the size must sit inside `actions:`.
        large = STATE_LARGE in actions or 'CYStateActionButton' in actions or 'CYStateActions' in actions
        if STATE_SMALL.search(actions) or not large:
            out.append((line_at(match.start()), STATE_ACTION_SIZE, text[match.start():match.start() + 80].split('\n')[0].strip()))
    return out
def state_card_hits(lines, pattern=STATE_VIEW, kind=STATE_CARD):
    """`ContentUnavailableView` (or, with `LOADING_VIEW`, a page loading view) as a direct `List` / `Form` row with
    no `.listRowBackground` in its modifier chain."""
    text = ''
    starts = []
    for number, code in lines:
        starts.append((len(text), number))
        text += code + '\n'

    def line_at(pos):
        found = starts[0][1] if starts else 1
        for offset, number in starts:
            if offset > pos:
                break
            found = number
        return found

    def skip(i):
        while i < len(text) and text[i] in ' \t\n':
            i += 1
        return i

    found = {m.start(): m.end() for m in pattern.finditer(text)}
    targets = sorted(found)
    if not targets:
        return []
    wanted = set(targets)
    labels = []
    context = {}
    in_string = False
    index = 0
    while index < len(text):
        ch = text[index]
        if index in wanted:
            context[index] = list(labels)
        if in_string:
            if ch == '\\':
                index += 2
                continue
            if ch in '"\n':
                in_string = False
        elif ch == '"':
            in_string = True
        elif ch == '{':
            word = re.search(r'(\w+)\s*(\([^()]*\))?\s*$', text[max(0, index - 60):index])
            labels.append(word.group(1) if word else '')
        elif ch == '}' and labels:
            labels.pop()
        index += 1
    out = []
    for start in targets:
        stack = context.get(start, [])
        container = max([i for i, name in enumerate(stack) if name in STATE_CARD_CONTAINERS] + [-1])
        if container < 0 or any(name in STATE_CARD_NESTED for name in stack[container + 1:]):
            continue
        i = skip(found[start])
        end = i
        if i < len(text) and text[i] == '(':
            j = _match_close(text, i, '(', ')')
            if j < 0:
                continue
            end = j + 1
            i = skip(end)
        if i < len(text) and text[i] == '{':
            while True:
                j = _match_close(text, i, '{', '}')
                if j < 0:
                    break
                end = j + 1
                k = skip(end)
                labelled = re.match(r'(description|actions)\s*:\s*\{', text[k:])
                if not labelled:
                    break
                i = k + labelled.end() - 1
        pos = end
        while True:
            k = skip(pos)
            modifier = re.match(r'\.(\w+)', text[k:])
            if not modifier:
                break
            q = k + modifier.end()
            if q < len(text) and text[q] == '(':
                q = _match_close(text, q, '(', ')') + 1
                if q <= 0:
                    break
            if q < len(text) and text[q] == '{':
                q = _match_close(text, q, '{', '}') + 1
                if q <= 0:
                    break
            pos = q
        chain = text[end:pos]
        if kind == LOADING_CARD and not text.startswith('CY', start) and 'maxWidth: .infinity' not in chain:
            continue
        if 'listRowBackground' not in chain:
            out.append((line_at(start), kind, text[start:start + 80].split('\n')[0].strip()))
    return out


SHRINK_WORDS = 'shrink words'
# One type system (brief 01:40 "fix truncation by stacking, never by shrinking type"; OWNER RULE 2): on a clean
# (level B / C) page a label / title / button word keeps its Dynamic Type size and wraps or stacks. A
# `.minimumScaleFactor(<1)` is for numbers (counts, amounts, codes), initials in a fixed avatar and level-A art only.
SHRINK_PATTERN = re.compile(r'\.minimumScaleFactor\(')
SHRINK_NUMERIC = re.compile(r'numericTitle|\.data(?:2?XL|L|M)\b|monospacedDigit|\.monospaced\(|prefix\(1\)|monogram|'
                            r'initial|format:|registrationNumber|\bamount|\bbalance|\bcount|\bvalue\b|\.value\b|score|'
                            r'price|distance|digits|\\\(\w+\)\s*/\s*\\\(', re.I)
MANUAL_PAGING = 'manual paging'
# One paging pattern (ADA 11-28 §3 Refresh / paging): the MP loads the next page on `onReachBottom`. A "Load more"
# button with no `.onAppear` / `.task` beside it makes the player find and tap it; `CYLoadMoreRow` does both.
PAGING_EN = re.compile(r'^(?:Load more|Load earlier|Show more)\b')
PAGING_AUTO = re.compile(r'\.onAppear\b|\.task\s*[({]|CYLoadMoreRow\b')
_PAGING_KEYS = None


def paging_keys():
    """Catalog keys whose English value is a short "Load more" / "Load earlier" / "Show more" title."""
    global _PAGING_KEYS
    if _PAGING_KEYS is None:
        keys = set()
        catalog = ROOT / 'Resources' / 'Localizable.xcstrings'
        if catalog.exists():
            for key, entry in json.loads(catalog.read_text(encoding='utf-8')).get('strings', {}).items():
                value = entry.get('localizations', {}).get('en', {}).get('stringUnit', {}).get('value', '')
                if PAGING_EN.match(value) and len(value) < 40:
                    keys.add(key)
        _PAGING_KEYS = keys
    return _PAGING_KEYS


def manual_paging_hits(lines):
    keys = paging_keys()
    hits = []
    last = -10
    for index, (number, code) in enumerate(lines):
        named = [m.group(1) for m in re.finditer(r'"([A-Za-z0-9_.]+)"', code)]
        if not any(k in keys for k in named):
            continue
        if not any('Button' in c for _, c in lines[max(0, index - 3):index + 1]):
            continue
        if any(PAGING_AUTO.search(c) for _, c in lines[max(0, index - 6):index + 9]):
            continue
        if hits and index - last <= 3:
            continue  # the same button's label / accessibility lines
        hits.append((number, MANUAL_PAGING, code.strip()))
        last = index
    return hits


SECTION_SPACING = 'section spacing'
# One list rhythm: CYScreenStyle sets `.listSectionSpacing(CYSpacing.xxl)` once; a page re-setting a number drifts.
SECTION_SPACING_PATTERN = re.compile(r'\.listSectionSpacing\(\s*(?!\.compact\b|\.default\b)')
DUPLICATE_TYPE = 'duplicate type'
UNDECLARED_STATE = 'undeclared state'
HEADER_FONT = 'header font'
# One section-header look: a List/Form `header: { … }` closure inherits the system header style (footnote, secondary).
# A heading-size font, bold weight or primary colour inside it makes one section shout next to its siblings.
HEADER_OPEN = re.compile(r'\bheader:\s*\{')
HEADER_FONT_PATTERN = re.compile(
    r'\.cyText\(\s*\.(?:sectionTitle|cardTitle|headline|largeTitle|title\w*|display\w*)\b'
    r'|\.font\(\s*\.(?:headline|largeTitle|title\w*)\b'
    r'|\.(?:bold|fontWeight)\(\s*(?:\.(?:bold|semibold|heavy|black))?\s*\)'
    # `CYSectionHeader` is the `.headline` header for scroll pages; inside a List/Form `header:` it must be system text.
    r'|\bCYSectionHeader\(')
RAW_COUNT = 'raw count'
# One count style (ADA audit cross-screen): a big number is `.cyText(.dataXL)` (largeTitle, bold, rounded, monospaced
# digits), a card stat / price is `.cyText(.numericTitle)` (title3, semibold, monospaced digits). A raw
# `.font(.largeTitle…|.title…|.title2…|.title3…)` + `.monospacedDigit()` on the same chain draws it in a second face
# and weight.
RAW_COUNT_FONT = re.compile(r'\.font\(\s*\.(?:largeTitle|title|title2|title3)\b')
RAW_COUNT_DIGITS = re.compile(r'\.monospacedDigit\(\)')
RATING_HUE = 'rating hue'
# One rating / starred hue (ADA audit §3 accent colours): review stars, place rating and the starred-friend mark were
# orange on some pages and yellow on others. A `star.fill` drawn in a raw `.yellow` / `.orange` within 6 lines uses
# `CYColor.ratingStar` (a first-place / medal star uses `CYColor.medalGold`). Celebration art keeps its own colour
# through an allowed entry with a reason.
RATING_STAR = re.compile(r'systemName:\s*(?:[^)]*\?\s*)?"star\.fill"')
RATING_RAW_HUE = re.compile(r'\.(?:foregroundStyle|foregroundColor|tint)\(\s*(?:[^()]*?[?:]\s*)?(?:Color)?\.(?:yellow|orange)\b')
STATUS_HUE = 'status hue'
# One status hue (ADA audit §3 accent colours, ds-consistency run 47): a done / warning / failed glyph drew in the raw
# system `.green` / `.orange` / `.red` on some pages and in `CYColor.successText` / `warningText` / `dangerText` on
# others. A `checkmark…` / `exclamationmark…` / `xmark…` symbol with a raw green / orange / red foreground on the same
# line uses the semantic token. Games, story, maps and other effect surfaces keep their own HUD colours.
STATUS_GLYPH = re.compile(r'systemName:\s*"(?:checkmark|exclamationmark|xmark)[\w.]*"')
# A raw hue also counts inside a ternary branch (`.foregroundStyle(done ? Color.green : .secondary)`, run 50).
FG_OPEN = r'\.(?:foregroundStyle|foregroundColor)\(\s*(?:[^()]*?[?:]\s*)?'
STATUS_RAW_HUE = re.compile(FG_OPEN + r'(?:Color)?\.(?:green|orange|red)\b')
ERROR_TEXT_HUE = 'error text hue'
# One error-text hue (ADA audit §3 accent colours, ds-consistency run 48): inline save-failed / validation / upload
# failure copy drew in raw system `.red` on 14 pages and in `CYColor.dangerText` everywhere else. A raw red foreground
# on styled text (a `.font(` on the line or within 3 lines above) uses the semantic token.
ERROR_TEXT_RAW_RED = re.compile(FG_OPEN + r'(?:Color)?\.red\b')
WARNING_HUE = 'warning hue'
# One warning hue (ADA audit §3 accent colours, ds-consistency run 48): pending / locked / offline / at-risk glyphs and
# notes drew in raw system `.orange` on 28 pages and in `CYColor.warningText` everywhere else.
WARNING_RAW_ORANGE = re.compile(FG_OPEN + r'(?:Color)?\.orange\b')
SEMANTIC_HUE = 'semantic hue'
# One success / info hue (ds-consistency run 49): saved / claimed / redeemed copy drew in raw `.green` and ticket
# upcoming / time tags in raw `.blue` on 6 pages, the semantic tokens everywhere else.
SEMANTIC_RAW_HUE = re.compile(FG_OPEN + r'(?:Color)?\.(?:green|blue)\b')
ACCENT_HUE = 'accent hue'
# One brand voice (OWNER RULE 3: a single accent `CYColor.brand` plus semantic colours; ds-consistency run 50): a raw
# system `.purple` / `.pink` / `.yellow` / `.teal` / `.indigo` / `.mint` / `.cyan` / `.brown` foreground on a clean page
# is a second accent. Use `CYColor.brand`, a semantic token, `CYColor.ratingStar` or the medal tiers; art keeps its
# colour through an allowed entry with a reason. Effect surfaces (games, story, maps, pay, celebrations) are exempt.
ACCENT_RAW_HUE = re.compile(FG_OPEN + r'(?:Color)?\.(?:purple|pink|yellow|teal|indigo|mint|cyan|brown)\b')
CARD_SHADOW = 'card shadow'
# One card pattern (ds-consistency run 52): `CYDomainCardModifier` dropped its shadow in native restyle r1, but
# `CYActivityFeedCard` and `CYImageCard` still cast one, so the same feed showed flat and lifted cards side by side.
SHADOW_CALL = re.compile(r'\.shadow\s*\(')
EFFECT_ON_CLEAN = 'effect on clean page'
# OWNER RULE 3 (11-28): the 11-26 no-op effects are restored, but only for games, story flow, payment, maps and
# celebration moments. Every other page stays clean (system components, no glow / foil / particles / glass).
EFFECT_PATTERN = re.compile(
    r'(?<![\w.])(?:CYBurst|CYConfettiBurst|CYStarBloom|CYFogLayer|CYEdgeGlow|CYCelebrationMoment|CYJoinReward|'
    r'CYGlassCarousel|CYGlassSliver|CYCarouselBackdrop|CYWeatherScene)\s*[(<]'
    r'|\.(?:cyFoil|cyFoilSheen|cyEdgeGlow|cyUnlockCelebration)\s*\(')
EFFECT_SURFACE_DIRS = ('App/NativeR2/Games/', 'App/NativeR2/Story/', 'App/NativeR2/FreeExplore/',
                       'App/NativeR2/CityOrientation/', 'App/NativeR2/MapHome/', 'App/NativeR2/Motion/')
# Page files of the distinctive surfaces, by name: play / game / chapter / story, payment, journey and roam maps,
# celebration and reward moments.
EFFECT_SURFACE_NAME = re.compile(
    r'^App/(?:[^/]+/)*(?:Play(?!er)\w*|\w*Game\w*|\w*Chapter\w*|\w*Story\w*|\w*Pay(?!out)\w*|\w*Checkout\w*|'
    r'JourneyReport\w*|FreeExplor\w*|RoamLive\w*|RoamFinish\w*|RoamFog\w*|CityRoam\w*|RoamCreatedStamp\w*|'
    r'RoamStampCamera\w*|\w*StampCapture\w*|\w*Celebration\w*|\w*Reward\w*)\.swift$')
# The kit itself: definitions and the celebration / album / medal hosts that compose them.
EFFECT_KIT_FILES = tuple('App/DesignSystem/' + n + '.swift' for n in (
    'CYBurst', 'CYEdgeGlow', 'CYFoil', 'CYRoamKit', 'CYSignature', 'CYStarBloom', 'CYGlassCarousel', 'CYAlbum',
    'CYCollectible', 'CYBadgeCraft', 'CYCelebrationViews', 'CYCelebrationEngine', 'CYJoinReward', 'CYNightGlass',
    'CYWeatherScene'))


def STATUS_HUE_LINE(code):
    # A warning glyph on the same line already counts as `status hue`; never report one line twice.
    glyph = STATUS_GLYPH.search(code)
    return bool(glyph and STATUS_RAW_HUE.search(code[glyph.start():]))


def effect_surface(rel):
    return rel in EFFECT_KIT_FILES or rel.startswith(EFFECT_SURFACE_DIRS) or bool(EFFECT_SURFACE_NAME.match(rel))


KINDS = (RAW_FONT, TRACKING, ROOT_TITLE, PUSHED_LARGE, TITLE_MODE, HIDDEN_NAV, CUSTOM_BACK, BUTTON_STYLE, POPUP_SCRIM,
         RAW_COLOUR, LIST_STYLE, CUSTOM_SHEET, CUSTOM_TABS, FONT_DESIGN, CUSTOM_SEARCH, TEXT_ON_ART, RAW_SEGMENTED,
         LEADING_ACTION, DONE_LEADING, RAW_RADIUS, LINE_SPACING, STATUS_CAPSULE, SILENT_SPINNER, PAGE_SPINNER, BUSY_SWAP, HAND_DIVIDER,
         ALL_CAPS, GRID_LINK, FIXED_SURFACE, DARK_BACKING, LOCALE_MONEY, REFRESH_NO_PULL, SECTION_SPACING, DUPLICATE_TYPE,
         UNDECLARED_STATE, UNTYPED_HAPTIC, HEADER_FONT, EFFECT_ON_CLEAN, RAW_COUNT,
         MANUAL_PAGING, RATING_HUE, STATUS_HUE, ERROR_TEXT_HUE, WARNING_HUE, SEMANTIC_HUE,
         ACCENT_HUE, CARD_SHADOW, SHRINK_WORDS, RAW_ACCENT, LOCKED_LOOK, AVATAR_FALLBACK,
         MONOGRAM_AVATAR, BADGE_ART, DEVICE_DATE, LEVEL_TEXT, STATE_ACTION_SIZE, STATE_CARD,
         LOADING_CARD, SECTION_FAILURE, RETRY_WORD)

# The five player tab roots (Core/RootTab.swift, QuestifyApp root TabView) and the files that own their title.
# 漫游 is the full-screen map home: its chrome is allowed in the baseline instead.
TAB_ROOTS = (
    'App/HomeFeedView.swift',                 # 首页 (SessionHomeFeedView -> HomeFeedView)
    'App/DiscoveryTemplateBrowserView.swift', # 发布 (PublishTabRootView -> isTabRoot: true)
    'App/ClubHomeView.swift',                 # 俱乐部
    'App/AccountView.swift',                  # 我的 (signed in, PassportView -> AccountView)
    'App/WelcomeView.swift',                  # 我的 (signed out)
)

SKIP_PARTS = ('Merchant', 'Fixture', 'DesignFixtures/', 'Diagnostics')
FONT_SCALE_FILES = ('App/DesignSystem/CYDesignTokens.swift',)
COLOUR_EXEMPT_PREFIXES = ('App/DesignSystem/', 'App/Theme/')

FONT_PATTERNS = (
    re.compile(r'\.system\s*\(\s*size\s*:'),
    re.compile(r'\.font\s*\(\s*\.custom\s*\('),
    re.compile(r'\bFont\.custom\s*\('),
    re.compile(r'\bUIFont\.systemFont\s*\(\s*ofSize\s*:'),
    re.compile(r'\bUIFont\s*\(\s*name\s*:'),
)
SCALED_METRIC = re.compile(r'@ScaledMetric\b[^\n]*?\bvar\s+(\w+)')
SYSTEM_SIZE_ARG = re.compile(r'\.system\s*\(\s*size\s*:\s*(\w+)\s*[,)]')
TRACKING_PATTERN = re.compile(r'\.(?:tracking|kerning)\s*\(')
LARGE_PATTERN = re.compile(r'\.navigationBarTitleDisplayMode\s*\(\s*\.large\s*\)')
TITLE_PATTERN = re.compile(r'\.(?:navigationTitle|appNavigationTitle)\s*\(')
ANY_MODE_PATTERN = re.compile(r'\.navigationBarTitleDisplayMode\s*\(|\.cyPageTitle\s*\(|\.cyLargePageTitle\s*\(|\.cyRootHeader\s*\(')
TITLE_MODE_EXEMPT = ('App/AppLocalizedString.swift',)
ROOT_HEADER_PATTERN = re.compile(r'\.cyRootHeader\s*\(')
HIDDEN_PATTERNS = (
    re.compile(r'\.navigationBarHidden\s*\(\s*true\s*\)'),
    re.compile(r'\.toolbar\s*\(\s*\.hidden\s*,\s*for\s*:\s*\.navigationBar\s*\)'),
    re.compile(r'\.toolbarBackground\s*\(\s*\.hidden\s*,\s*for\s*:\s*\.navigationBar\s*\)'),
    re.compile(r'\.navigationBarBackButtonHidden\s*\(\s*true\s*\)'),
)
# MP-style custom navigation chrome built from the design kit instead of the system bar (`cyGuardedBack` is the
# approved guarded exit and lives inside the design system).
CUSTOM_BACK_PATTERN = re.compile(r'(?<![\w.])(?:CYNavBar|CYBareBackButton|CYHeroBackButton)\s*[(<]')
# One button system: `.borderedProminent` / `.bordered` / `.borderless` or the CY styles in App/DesignSystem.
BUTTON_STYLE_PATTERNS = (
    re.compile(r'\bstruct\s+\w+\s*:\s*(?:Primitive)?ButtonStyle\b'),
    re.compile(r'\.buttonStyle\s*\(\s*\.questifyPrimary\s*\)'),
)
# A hand-made dimmed full-screen scrim = an MP popup copied as an overlay. MP popups are `.sheet` with detents.
POPUP_SCRIM_PATTERN = re.compile(r'Color\.black\.opacity\(\s*0?\.[2-8]\d*\s*\)\s*\.ignoresSafeArea\(')
# One list pattern: the app's list pages are `.insetGrouped` (the iOS Settings look); anything else is a mix.
LIST_STYLE_PATTERN = re.compile(r'\.listStyle\s*\(\s*(?!\.insetGrouped\b|InsetGroupedListStyle\s*\()([^)]*\)?)')
# Hand-made MP popups / half-screens instead of `.sheet` + detents.
CUSTOM_SHEET_PATTERNS = (
    re.compile(r'\.accessibilityAddTraits\s*\(\s*(?:\[[^\]]*)?\.isModal\b'),
    re.compile(r'(?:CYColor\.bgOverlay|Color\.black\.opacity\([^)]*\))\s*\.ignoresSafeArea\([^)]*\)\s*\.onTapGesture\b'),
    re.compile(r'\bCapsule\(\)[^\n]*\.frame\(\s*width:\s*[34]\d(?:\.\d+)?\s*,\s*height:\s*[4-6](?:\.\d+)?\s*\)'),
)
# Hand-made tab bars: a ForEach over tabs / segments whose items are Buttons tested against the selection.
TABS_FOREACH = re.compile(r'\bForEach\s*\([^\n]*\b(?:tabs|segments|\w*(?:Tab|Segment)\w*\.allCases)\b')
TABS_BUTTON = re.compile(r'\bButton\b')
TABS_SELECTED = re.compile(r'==\s*(?:self\.)?(?:selection|selected\w*|active|current|state\.selected\w*)\b|'
                           r'\b(?:isSelected|on)\s*=\s*\w+(?:\.\w+)?\s*==')
DS_TAB_BAR = re.compile(r'(?<![\w.])(?:CYNightTabBar|CYDomainTabBar)\s*\(')
APP_ROOT = 'App/QuestifyApp.swift'
# Hand-drawn search fields: the search symbol drawn next to a TextField.
BACKGROUND_OPEN = re.compile(r'\.background\s*[({]')
SEARCH_GLYPH = re.compile(r'Image\(systemName:\s*"magnifyingglass"\)')
FONT_DESIGN_PATTERN = re.compile(r'\bdesign\s*:\s*\.(?:rounded|serif)\b|\.fontDesign\s*\(\s*\.(?:rounded|serif)\b')
COLOUR_PATTERNS = (
    re.compile(r'(?<![\w.])(?:UI)?Color\s*\(\s*red\s*:'),
    re.compile(r'(?<![\w.])(?:UI)?Color\s*\(\s*hex\s*:'),
    re.compile(r'"#[0-9A-Fa-f]{6}(?:[0-9A-Fa-f]{2})?"'),
    re.compile(r'\b0x[0-9A-Fa-f]{6}\b'),
)


def player_files():
    for path in sorted((ROOT / 'App').rglob('*.swift')):
        rel = path.relative_to(ROOT).as_posix()
        if any(part in rel for part in SKIP_PARTS):
            continue
        yield rel, path


def strip_comments(line, state):
    """Drops `//` and `/* */` comments outside string literals. `state` carries an open block comment."""
    if not state['block'] and '/' not in line:
        return line
    out = []
    i = 0
    in_string = False
    while i < len(line):
        if state['block']:
            end = line.find('*/', i)
            if end < 0:
                return ''.join(out)
            state['block'] = False
            i = end + 2
            continue
        ch = line[i]
        if in_string:
            out.append(ch)
            if ch == '\\' and i + 1 < len(line):
                out.append(line[i + 1])
                i += 2
                continue
            if ch == '"':
                in_string = False
            i += 1
            continue
        if ch == '"':
            in_string = True
            out.append(ch)
            i += 1
            continue
        if line.startswith('//', i):
            break
        if line.startswith('/*', i):
            state['block'] = True
            i += 2
            continue
        out.append(ch)
        i += 1
    return ''.join(out)


def code_lines(text):
    """(line number, code) pairs without comments and without `#Preview { ... }` blocks."""
    state = {'block': False}
    preview_depth = None
    for number, raw in enumerate(text.split('\n'), start=1):
        code = strip_comments(raw, state)
        if preview_depth is None and re.match(r'\s*#Preview\b', code):
            preview_depth = 0
            opened = False
            for ch in code:
                if ch == '{':
                    preview_depth += 1
                    opened = True
                elif ch == '}':
                    preview_depth -= 1
            if opened and preview_depth <= 0:
                preview_depth = None
            continue
        if preview_depth is not None:
            preview_depth += code.count('{') - code.count('}')
            if preview_depth <= 0 and '}' in code:
                preview_depth = None
            continue
        yield number, code


def header_font_hits(lines):
    """`header: { … }` closures (brace-balanced over comment-free code lines) that set a heading font or weight."""
    out = []
    for index, (number, code) in enumerate(lines):
        match = HEADER_OPEN.search(code)
        if not match:
            continue
        depth = 1
        body = [(number, code[match.end():])]
        for later_number, later in lines[index + 1:index + 40]:
            body.append((later_number, later))
        for part_number, part in body:
            cut = len(part)
            for pos, ch in enumerate(part):
                depth += {'{': 1, '}': -1}.get(ch, 0)
                if depth == 0:
                    cut = pos
                    break
            if HEADER_FONT_PATTERN.search(part[:cut]):
                out.append((part_number, HEADER_FONT, part.strip()))
            if depth == 0:
                break
    return out


HEADER_CALL = re.compile(r'\bheader:\s*\{\s*([A-Z]\w*)\s*\(')
STRUCT_VIEW = re.compile(r'\bstruct\s+([A-Z]\w*)\s*:\s*View\b')
_WRAPPER_INDEX = None


def _struct_bodies(lines):
    """`struct Name: View { … }` bodies (brace-balanced) in one file: name -> [(number, code)]."""
    out = {}
    for index, (number, code) in enumerate(lines):
        match = STRUCT_VIEW.search(code)
        if not match:
            continue
        depth, started, body = 0, False, []
        for later_number, later in lines[index:index + 80]:
            body.append((later_number, later))
            for ch in later:
                if ch == '{':
                    depth, started = depth + 1, True
                elif ch == '}':
                    depth -= 1
            if started and depth <= 0:
                break
        out.setdefault(match.group(1), body)
    return out


def _wrapper_index():
    """Every player-file View struct body, so a header closure that calls a wrapper is checked across files."""
    global _WRAPPER_INDEX
    if _WRAPPER_INDEX is None:
        _WRAPPER_INDEX = {}
        for rel, path in player_files():
            if rel.startswith('App/DesignSystem/'):
                continue
            text = path.read_text(encoding='utf-8', errors='replace')
            for name, body in _struct_bodies(list(code_lines(text))).items():
                _WRAPPER_INDEX.setdefault(name, (rel, body))
    return _WRAPPER_INDEX


def header_wrapper_font_hits(lines):
    """`header: { Wrapper(…) }`: the wrapper View's own body must not set a heading font either (reported at its call)."""
    out = []
    local = _struct_bodies(lines)
    for index, (number, code) in enumerate(lines):
        match = HEADER_CALL.search(code)
        if not match:
            continue
        name = match.group(1)
        body = local.get(name) or _wrapper_index().get(name, (None, None))[1]
        if not body:
            continue
        for body_number, body_code in body:
            if HEADER_FONT_PATTERN.search(body_code):
                out.append((number, HEADER_FONT, f'{name} (line {body_number}): {body_code.strip()}'))
                break
    return out


def scan_file(rel, text):
    hits = []
    lines = list(code_lines(text))
    font_scale = rel in FONT_SCALE_FILES or rel.startswith('App/Theme/')
    colour_exempt = rel.startswith(COLOUR_EXEMPT_PREFIXES)
    design_system = rel.startswith('App/DesignSystem/')
    is_root = rel in TAB_ROOTS
    clean_effects_ok = effect_surface(rel)
    # `.system(size: x)` where `x` is an `@ScaledMetric` scales with Dynamic Type: that is the approved pattern.
    scaled = set(SCALED_METRIC.findall(text))
    prev_code = ''
    for number, code in lines:
        if DARK_BACKING_PATTERN.search(code) and (MATERIAL_BACKGROUND.search(prev_code) or MATERIAL_BACKGROUND.search(code)):
            hits.append((number, DARK_BACKING, code.strip()))
        prev_code = code
        sized = SYSTEM_SIZE_ARG.findall(code)
        scaled_only = bool(sized) and all(name in scaled for name in sized) and not any(
            p.search(code) for p in FONT_PATTERNS[1:])
        if not font_scale and not scaled_only and any(p.search(code) for p in FONT_PATTERNS):
            hits.append((number, RAW_FONT, code.strip()))
        if not font_scale and TRACKING_PATTERN.search(code):
            hits.append((number, TRACKING, code.strip()))
        if LARGE_PATTERN.search(code) and not is_root and not design_system:
            hits.append((number, PUSHED_LARGE, code.strip()))
        if not design_system and any(p.search(code) for p in HIDDEN_PATTERNS):
            hits.append((number, HIDDEN_NAV, code.strip()))
        if not design_system and CUSTOM_BACK_PATTERN.search(code):
            hits.append((number, CUSTOM_BACK, code.strip()))
        if not design_system and any(p.search(code) for p in BUTTON_STYLE_PATTERNS):
            hits.append((number, BUTTON_STYLE, code.strip()))
        if not design_system and POPUP_SCRIM_PATTERN.search(code):
            hits.append((number, POPUP_SCRIM, code.strip()))
        if not colour_exempt and any(p.search(code) for p in COLOUR_PATTERNS):
            hits.append((number, RAW_COLOUR, code.strip()))
        if not design_system and LIST_STYLE_PATTERN.search(code):
            hits.append((number, LIST_STYLE, code.strip()))
        if not design_system and any(p.search(code) for p in CUSTOM_SHEET_PATTERNS):
            hits.append((number, CUSTOM_SHEET, code.strip()))
        if not font_scale and not design_system and FONT_DESIGN_PATTERN.search(code):
            hits.append((number, FONT_DESIGN, code.strip()))
        if RETRY_PAIR.search(code):
            hits.append((number, RETRY_WORD, code.strip()))
        if not design_system and RAW_SEGMENTED_PATTERN.search(code):
            hits.append((number, RAW_SEGMENTED, code.strip()))
        if not colour_exempt and RAW_RADIUS_PATTERN.search(code):
            hits.append((number, RAW_RADIUS, code.strip()))
        if not colour_exempt and LINE_SPACING_PATTERN.search(code):
            hits.append((number, LINE_SPACING, code.strip()))
        if not colour_exempt and SECTION_SPACING_PATTERN.search(code):
            hits.append((number, SECTION_SPACING, code.strip()))
        if not clean_effects_ok and EFFECT_PATTERN.search(code):
            hits.append((number, EFFECT_ON_CLEAN, code.strip()))
        if UNTYPED_HAPTIC_PATTERN.search(code):
            hits.append((number, UNTYPED_HAPTIC, code.strip()))
        if not colour_exempt and HAND_DIVIDER_PATTERN.search(code):
            hits.append((number, HAND_DIVIDER, code.strip()))
        if ALL_CAPS_PATTERN.search(code):
            hits.append((number, ALL_CAPS, code.strip()))
        if FIXED_SURFACE_PATTERN.search(code):
            hits.append((number, FIXED_SURFACE, code.strip()))
        if LOCALE_MONEY_PATTERN.search(code):
            hits.append((number, LOCALE_MONEY, code.strip()))
        if not colour_exempt and STATUS_CAPSULE_SHAPE.search(code) and STATUS_CAPSULE_TINT.search(code) and 'strokeBorder' not in code:
            hits.append((number, STATUS_CAPSULE, code.strip()))
        if not design_system and rel != APP_ROOT and DS_TAB_BAR.search(code):
            hits.append((number, CUSTOM_TABS, code.strip()))
    if not clean_effects_ok:
        for index, (number, code) in enumerate(lines):
            if not SHRINK_PATTERN.search(code):
                continue
            window = ' '.join(c for _, c in lines[max(0, index - 8):index + 1])
            if not SHRINK_NUMERIC.search(window):
                hits.append((number, SHRINK_WORDS, code.strip()))
    if not colour_exempt:
        for index, (number, code) in enumerate(lines):
            if not STATUS_CAPSULE_OPEN.search(code) or STATUS_CAPSULE_SHAPE.search(code):
                continue
            window = ' '.join(c for _, c in lines[index + 1:index + 3])
            if STATUS_CAPSULE_SHAPE.search(window) and STATUS_CAPSULE_TINT.search(window) and 'strokeBorder' not in window:
                hits.append((number, STATUS_CAPSULE, code.strip()))
    if not design_system:
        for index, (number, code) in enumerate(lines):
            if (SILENT_SPINNER_PATTERN.match(code) and index + 1 < len(lines) and SILENT_SPINNER_FRAME.match(lines[index + 1][1])) \
                    or SILENT_SPINNER_INLINE.search(code):
                hits.append((number, SILENT_SPINNER, code.strip()))
            if PAGE_SPINNER_LOADER.search(code):
                nxt = lines[index + 1][1] if index + 1 < len(lines) else ''
                before = lines[index - 1][1] if index else ''
                head = code[:PAGE_SPINNER_LOADER.search(code).start()]
                if PAGE_SPINNER_PAGE.search(code) or PAGE_SPINNER_PAGE.search(nxt) or PAGE_SPINNER_BEFORE.search(before) \
                        or PAGE_SPINNER_SECTION.match(code) or PAGE_SPINNER_SAME_LINE.search(head):
                    window = ' '.join(c for _, c in lines[max(0, index - 4):index + 2])
                    reload = False
                    for back in range(index - 1, max(-1, index - 7), -1):
                        if 'CYSkeleton(' in lines[back][1]:
                            between = [c for _, c in lines[back + 1:index]] + [head]
                            reload = any(PAGE_SPINNER_RELOAD_ELSE.match(c) or '} else' in c for c in between)
                            break
                    for ahead in range(index + 1, min(len(lines), index + 7)):
                        if reload:
                            break
                        if 'CYSkeleton(' in lines[ahead][1]:
                            between = [c for _, c in lines[index + 1:ahead + 1]]
                            reload = any(PAGE_SPINNER_RELOAD_ELSE.match(c) or '} else' in c for c in between)
                            break
                    if not PAGE_SPINNER_EXEMPT.search(window) and not reload:
                        hits.append((number, PAGE_SPINNER, code.strip()))
            if PAGE_SPINNER_HSTACK.search(code) and not PAGE_SPINNER_LOADER.search(code):
                body = [c for _, c in lines[index:index + 4]]
                spinner = 'ProgressView()' in code or (len(body) > 1 and body[1].strip().startswith('ProgressView()'))
                before = lines[index - 1][1] if index else ''
                if spinner and PAGE_SPINNER_HSTACK_WORDS.search(' '.join(body)) and PAGE_SPINNER_BEFORE.search(before) \
                        and not PAGE_SPINNER_EXEMPT.search(' '.join(body)):
                    hits.append((number, PAGE_SPINNER, code.strip()))
            if PAGE_SPINNER_HOST.match(code):
                window = [c for _, c in lines[max(0, index - 4):index]]
                image = any('AsyncImage' in c for _, c in lines[max(0, index - 12):index])
                if not image and not any(BUSY_SWAP_BUTTON.search(c) for c in window):
                    hits.append((number, PAGE_SPINNER, code.strip()))
            swap = BUSY_SWAP_ONE_LINE.search(code) or (SILENT_SPINNER_PATTERN.match(code) and index + 1 < len(lines)
                                                       and BUSY_SWAP_ELSE.match(lines[index + 1][1]))
            if swap:
                window = [c for _, c in lines[max(0, index - 4):index + 1]]
                if any(BUSY_SWAP_BUTTON.search(c) for c in window) and not any(BUSY_SWAP_EXEMPT.search(c) for c in window):
                    hits.append((number, BUSY_SWAP, code.strip()))
        for index, (number, code) in enumerate(lines):
            if not LEADING_PLACEMENT.search(code):
                continue
            window = ' '.join(c for _, c in lines[index:index + 3])
            if LEADING_ACTION_CONTENT.search(window):
                hits.append((number, LEADING_ACTION, code.strip()))
        for index, (number, code) in enumerate(lines):
            if not DONE_LEADING_PLACEMENT.search(code):
                continue
            item = [code] + [c for _, c in lines[index + 1:index + 3]]
            cut = next((i for i, c in enumerate(item) if i and 'ToolbarItem' in c), len(item))
            window = ' '.join(item[:cut])
            around = ' '.join(c for _, c in lines[max(0, index - 8):index + 9])
            if DONE_BUTTON.search(window) and 'confirmationAction' not in around:
                hits.append((number, DONE_LEADING, code.strip()))
        for index, (number, code) in enumerate(lines):
            if not TABS_FOREACH.search(code):
                continue
            window = ' '.join(c for _, c in lines[index:index + 8])
            if TABS_BUTTON.search(window) and TABS_SELECTED.search(window):
                hits.append((number, CUSTOM_TABS, code.strip()))
        for index, (number, code) in enumerate(lines):
            match = BACKGROUND_OPEN.search(code)
            if match and any('CYCoverArt(' in c for c in [code[match.start():]] + [c for _, c in lines[index + 1:index + 2]]):
                hits.append((number, TEXT_ON_ART, code.strip()))
        for index, (number, code) in enumerate(lines):
            if not GRID_OPEN.search(code):
                continue
            container = next((m.group(1) for _, c in reversed(lines[max(0, index - 80):index])
                              for m in [GRID_CONTAINER.search(c)] if m), None)
            if container != 'List':
                continue
            cell = lines[index + 1:index + 10]
            link = next(((n, c) for n, c in cell if 'NavigationLink' in c), None)
            if not link:
                # The cell may be a same-file helper (`link(slot…)`) whose body is the NavigationLink.
                called = {m.group(1) for _, c in cell for m in GRID_HELPER_CALL.finditer(c)}
                for at, (_, c) in enumerate(lines):
                    m = GRID_HELPER_DECL.search(c)
                    if m and m.group(1) in called:
                        link = next(((n, d) for n, d in lines[at:at + 12] if 'NavigationLink' in d), None)
                        if link:
                            break
            if link:
                hits.append((link[0], GRID_LINK, link[1].strip()))
        if not any('.refreshable' in c for _, c in lines) and any(REFRESH_SCROLL.search(c) for _, c in lines):
            for index, (number, code) in enumerate(lines):
                if REFRESH_GLYPH.search(code) and any(REFRESH_TOOLBAR.search(c) for _, c in lines[max(0, index - 8):index + 1]):
                    hits.append((number, REFRESH_NO_PULL, code.strip()))
        for index, (number, code) in enumerate(lines):
            if SEARCH_GLYPH.search(code) and any('TextField(' in c for _, c in lines[index:index + 4]):
                hits.append((number, CUSTOM_SEARCH, code.strip()))
    if not design_system and rel not in TITLE_MODE_EXEMPT and not any(ANY_MODE_PATTERN.search(c) for _, c in lines):
        for number, code in lines:
            if TITLE_PATTERN.search(code):
                hits.append((number, TITLE_MODE, code.strip()))
    if not design_system:
        hits.extend(header_font_hits(lines))
        hits.extend(header_wrapper_font_hits(lines))
        hits.extend(manual_paging_hits(lines))
    if not design_system and not effect_surface(rel):
        # Games / story / play keep their own HUD numerals (OWNER RULE 3 level A).
        for index, (number, code) in enumerate(lines):
            if RAW_COUNT_FONT.search(code) and 'Image(' not in code and \
                    (RAW_COUNT_DIGITS.search(code) or (index + 1 < len(lines)
                                                       and lines[index + 1][1].lstrip().startswith('.monospacedDigit()'))):
                hits.append((number, RAW_COUNT, code.strip()))
    if not design_system:
        for index, (number, code) in enumerate(lines):
            if RATING_STAR.search(code):
                for near_number, near in lines[index:index + 7]:
                    if RATING_RAW_HUE.search(near):
                        hits.append((near_number, RATING_HUE, near.strip()))
                        break
    if not design_system and not effect_surface(rel):
        for number, code in lines:
            if STATUS_GLYPH.search(code) and STATUS_RAW_HUE.search(code[STATUS_GLYPH.search(code).start():]):
                hits.append((number, STATUS_HUE, code.strip()))
        for index, (number, code) in enumerate(lines):
            if ERROR_TEXT_RAW_RED.search(code) and \
                    any('.font(' in near for _, near in lines[max(0, index - 3):index + 1]):
                hits.append((number, ERROR_TEXT_HUE, code.strip()))
        for number, code in lines:
            if WARNING_RAW_ORANGE.search(code) and not STATUS_HUE_LINE(code):
                hits.append((number, WARNING_HUE, code.strip()))
            if SEMANTIC_RAW_HUE.search(code) and not STATUS_HUE_LINE(code):
                hits.append((number, SEMANTIC_HUE, code.strip()))
            if ACCENT_RAW_HUE.search(code) and not RATING_RAW_HUE.search(code):
                hits.append((number, ACCENT_HUE, code.strip()))
    for number, code in lines:
        if RAW_ACCENT_PATTERN.search(code):
            hits.append((number, RAW_ACCENT, code.strip()))
    if rel != LOCKED_LOOK_HOME:
        for number, code in lines:
            if LOCKED_LOOK_PATTERN.search(code):
                hits.append((number, LOCKED_LOOK, code.strip()))
    for index, (number, code) in enumerate(lines):
        if AVATAR_GLYPH.search(code) and any('.resizable()' in near for _, near in lines[index:index + 3]):
            hits.append((number, AVATAR_FALLBACK, code.strip()))
    if not effect_surface(rel):
        for index, (number, code) in enumerate(lines):
            if MONOGRAM_CALL.search(code) and 'Text(' in code and \
                    any(MONOGRAM_SHAPE.search(near) for _, near in lines[max(0, index - 6):index + 7]):
                hits.append((number, MONOGRAM_AVATAR, code.strip()))
    if not rel.startswith(BADGE_ART_HOME):
        for number, code in lines:
            if BADGE_ART_CALL.search(code):
                hits.append((number, BADGE_ART, code.strip()))
    for number, code in lines:
        if DEVICE_DATE_CALL.search(code) and 'locale' not in code:
            hits.append((number, DEVICE_DATE, code.strip()))
    if rel != LEVEL_TEXT_HOME:
        for number, code in lines:
            if LEVEL_TEXT_CALL.search(code):
                hits.append((number, LEVEL_TEXT, code.strip()))
    hits.extend(state_action_hits(lines))
    hits.extend(state_card_hits(lines))
    hits.extend(state_card_hits(lines, LOADING_VIEW, LOADING_CARD))
    if not rel.startswith('App/DesignSystem/'):
        for index, (number, code) in enumerate(lines):
            if not FAILURE_GLYPH.search(code):
                continue
            if not any('Label' in c for _, c in lines[max(0, index - 3):index + 1]):
                continue
            if any('ContentUnavailableView' in c for _, c in lines[max(0, index - 8):index + 1]):
                continue
            if any(FAILURE_RETRY.search(c) for _, c in lines[index:index + 8]):
                hits.append((number, SECTION_FAILURE, code.strip()))
    if not effect_surface(rel):
        for number, code in lines:
            if SHADOW_CALL.search(code):
                hits.append((number, CARD_SHADOW, code.strip()))
    if is_root:
        has_large = any(ROOT_HEADER_PATTERN.search(c) or LARGE_PATTERN.search(c) for _, c in lines)
        if not has_large:
            hits.append((1, ROOT_TITLE, 'tab root without .cyRootHeader(...) / .navigationBarTitleDisplayMode(.large)'))
    return hits


TYPE_DECL = re.compile(r'^\s*(?:@[\w.]+(?:\([^)]*\))?\s+)*((?:(?:public|internal|private|fileprivate|open|final|'
                       r'indirect|nonisolated|package)\s+)*)(struct|class|enum|protocol|actor|typealias|extension)\s+'
                       r'([A-Za-z_][\w.]*)([^{]*)')
DECL_NAMES = re.compile(r'\b(?:var|let)\s+([A-Za-z_]\w*)')
DECL_TUPLES = re.compile(r'\b(?:var|let)\s*\(([^)]*)\)')
DECL_LINE = re.compile(r'\b(?:let|var)\b')
DECL_LIST = re.compile(r',\s*([A-Za-z_]\w*)\s*[:=]')
CLOSURE_BINDINGS = re.compile(r'\$([A-Za-z_]\w*)\s*(?=,[^{}]*\bin\b|\bin\b)')
CAPTURE_LIST = re.compile(r'\[\s*((?:(?:weak|unowned)\s+)?[A-Za-z_]\w*\s*=[^\[\]]*)\]\s*(?:\([^)]*\)\s*)?(?:async\s+)?in\b')
CAPTURE_NAMES = re.compile(r'(?:^|,)\s*(?:(?:weak|unowned)\s+)?([A-Za-z_]\w*)\s*=')
INOUT_NAMES = re.compile(r'\b([A-Za-z_]\w*)\s*:\s*inout\b')
CASE_NAMES = re.compile(r'^\s*(?:indirect\s+)?case\s+([^:=(]+?)\s*(?:=|\(|$)')
BINDING_USE = re.compile(r'(?<![\w$.\\])\$([a-z_]\w*)')
ASSIGN_USE = re.compile(r'(?:(?<![\w$.\\])|\bself\.)([a-z_]\w*)\s*(?:[-+*/]?=)(?!=)')
NOT_ASSIGNABLE = {'_', 'self', 'super', 'try', 'await', 'return', 'in', 'let', 'var', 'case', 'where', 'if', 'guard',
                  'else', 'some', 'any', 'inout', 'static', 'lazy', 'weak', 'private', 'fileprivate', 'public'}


def blank_strings(code, state):
    """Replaces string-literal contents with spaces (keeps the quotes); `state['multi']` tracks a `\"\"\"` block."""
    if not state.get('multi') and '"' not in code:
        return code
    out = []
    i = 0
    in_string = False
    while i < len(code):
        if state.get('multi'):
            end = code.find('\"\"\"', i)
            if end < 0:
                out.append(' ' * (len(code) - i))
                return ''.join(out)
            state['multi'] = False
            out.append(' ' * (end - i) + '\"\"\"')
            i = end + 3
            continue
        if not in_string and code.startswith('\"\"\"', i):
            state['multi'] = True
            out.append('\"\"\"')
            i += 3
            continue
        ch = code[i]
        if in_string:
            if ch == '\\\\' and i + 1 < len(code):
                out.append('  ')
                i += 2
                continue
            if ch == '"':
                in_string = False
                out.append(ch)
            else:
                out.append(' ')
            i += 1
            continue
        if ch == '"':
            in_string = True
        out.append(ch)
        i += 1
    return ''.join(out)


def module_files():
    for top in ('App', 'Core'):
        for path in sorted((ROOT / top).rglob('*.swift')):
            yield path.relative_to(ROOT).as_posix(), path


def parse_module():
    """Top-level declarations and their bodies for every App/ + Core/ file (one Swift module)."""
    decls = []   # (name, kind, access, file, line, if-stack, inheritance)
    bodies = {}  # type name -> [(file, [(line, code)])]
    globals_declared = set()
    for rel, path in module_files():
        text = path.read_text(encoding='utf-8', errors='replace')
        sstate = {}
        depth = 0
        if_stack = []
        if_counter = 0
        current = None
        for number, code in code_lines(text):
            code = blank_strings(code, sstate)
            stripped = code.strip()
            if stripped.startswith('#if'):
                if_counter += 1
                if_stack.append([f'{rel}#{if_counter}', 0])
            elif stripped.startswith('#elseif') or stripped.startswith('#else'):
                if if_stack:
                    if_stack[-1][1] += 1
            elif stripped.startswith('#endif'):
                if if_stack:
                    if_stack.pop()
            if depth == 0 and current is None:
                m = TYPE_DECL.match(code)
                if m:
                    access, kind, name, rest = m.group(1), m.group(2), m.group(3), m.group(4)
                    if kind != 'extension':
                        decls.append((name, kind, access, rel, number, tuple(tuple(x) for x in if_stack), rest))
                    if '{' in code and kind in ('struct', 'class', 'enum', 'actor', 'extension'):
                        current = (name.split('.')[-1] if kind == 'extension' else name, [])
                elif not stripped.startswith('func') and depth == 0:
                    globals_declared.update(DECL_NAMES.findall(code))
            if current is not None:
                current[1].append((number, code))
            depth += code.count('{') - code.count('}')
            if current is not None and depth <= 0:
                bodies.setdefault(current[0], []).append((rel, current[1]))
                current = None
                depth = 0
    return decls, bodies, globals_declared


def exclusive(a, b):
    """True when two `#if` stacks put the declarations in different branches of the same `#if` group."""
    branches = dict(a)
    return any(key in branches and branches[key] != branch for key, branch in b)


def duplicate_type_hits(decls):
    by_name = {}
    for d in decls:
        if d[1] == 'typealias' and '.' in d[0]:
            continue
        by_name.setdefault(d[0], []).append(d)
    hits = {}
    for name, rows in by_name.items():
        if len(rows) < 2:
            continue
        for row in rows:
            clashes = []
            for other in rows:
                if other is row or exclusive(row[5], other[5]):
                    continue
                private_row = 'private' in row[2]
                private_other = 'private' in other[2]
                if (private_row or private_other) and row[3] != other[3]:
                    continue
                clashes.append(f'{other[3]}:{other[4]}')
            if clashes:
                hits.setdefault(row[3], []).append(
                    (row[4], DUPLICATE_TYPE, f'{row[1]} {name} also declared at ' + ', '.join(clashes[:3])))
    return hits


def undeclared_state_hits(decls, bodies, globals_declared):
    views = {d[0] for d in decls if d[1] == 'struct' and re.search(r'\bView\b', d[6] or '')}
    hits = {}
    for name in sorted(views):
        parts = bodies.get(name, [])
        declared = set(globals_declared)
        for _, lines in parts:
            for _, code in lines:
                declared.update(DECL_NAMES.findall(code))
                declared.update(INOUT_NAMES.findall(code))
                declared.update(CLOSURE_BINDINGS.findall(code))
                for group in CAPTURE_LIST.findall(code):
                    declared.update(CAPTURE_NAMES.findall(group))
                if DECL_LINE.search(code):
                    declared.update(DECL_LIST.findall(code))
                for group in DECL_TUPLES.findall(code):
                    declared.update(re.findall(r'[A-Za-z_]\w*', group))
                m = CASE_NAMES.match(code)
                if m:
                    declared.update(re.findall(r'(?<![.\w])([a-z_]\w*)', m.group(1)))
        for rel, lines in parts:
            for number, code in lines:
                used = set(BINDING_USE.findall(code))
                used.update(n for n in ASSIGN_USE.findall(code) if n not in NOT_ASSIGNABLE)
                for n in sorted(used):
                    if n in declared or (n.startswith('_') and n[1:] in declared):
                        continue
                    hits.setdefault(rel, []).append(
                        (number, UNDECLARED_STATE, f'{name}: `{n}` used but never declared: {code.strip()}'))
    return hits


def module_hits():
    decls, bodies, globals_declared = parse_module()
    out = {}
    for source in (duplicate_type_hits(decls), undeclared_state_hits(decls, bodies, globals_declared)):
        for rel, rows in source.items():
            out.setdefault(rel, []).extend(rows)
    return out


def catalog_retry_hits():
    """`Resources/**/*.xcstrings` entries whose zh-Hans value is exactly 重试 but whose en value is not "Retry"."""
    out = {}
    for path in sorted((ROOT / 'Resources').rglob('*.xcstrings')):
        rel = path.relative_to(ROOT).as_posix()
        if 'merchant' in rel.lower():
            continue
        text = path.read_text(encoding='utf-8')
        try:
            strings = json.loads(text).get('strings', {})
        except ValueError:
            continue
        for key, entry in strings.items():
            if 'merchant' in key.lower():
                continue
            loc = entry.get('localizations', {})
            zh = loc.get('zh-Hans', {}).get('stringUnit', {}).get('value')
            en = loc.get('en', {}).get('stringUnit', {}).get('value')
            if zh == '重试' and en is not None and en != 'Retry':
                quoted = json.dumps(key, ensure_ascii=False)
                at = text.find(quoted + ' :')
                if at < 0:
                    at = text.find(quoted + ':')
                number = text.count('\n', 0, at) + 1 if at >= 0 else 0
                out.setdefault(rel, []).append((number, RETRY_WORD, f'{key}: en "{en}" for zh 重试'))
    return out


def scan():
    result = {}
    for rel, path in player_files():
        hits = scan_file(rel, path.read_text(encoding='utf-8', errors='replace'))
        if hits:
            result[rel] = hits
    for rel, hits in module_hits().items():
        result.setdefault(rel, []).extend(hits)
    for rel, hits in catalog_retry_hits().items():
        result.setdefault(rel, []).extend(hits)
    missing = [r for r in TAB_ROOTS if not (ROOT / r).exists()]
    for rel in missing:
        result[rel] = [(0, ROOT_TITLE, 'tab root file is missing: update TAB_ROOTS')]
    return result


def counts(hits):
    out = {}
    for _, kind, _ in hits:
        out[kind] = out.get(kind, 0) + 1
    return out


UNMOUNTED_REASON = 'unmounted internal screen'
VIEW_DECL_PATTERN = re.compile(r'^(?:public\s+|internal\s+|private\s+|fileprivate\s+)?struct\s+([A-Za-z_][A-Za-z0-9_]*)\s*:\s*View\b', re.M)


def mounted_unmounted(allowed):
    """Allowed entries justified as unmounted whose view is now called from a non-fixture App file."""
    marked = sorted(rel for rel, kinds in allowed.items()
                    if any(str(r).startswith(UNMOUNTED_REASON) for r in kinds.values()))
    if not marked:
        return []
    names = {}
    for rel in marked:
        path = ROOT / rel
        if path.exists():
            for name in VIEW_DECL_PATTERN.findall(path.read_text(encoding='utf-8')):
                names[name] = rel
    if not names:
        return []
    call = re.compile(r'\b(' + '|'.join(sorted(names)) + r')\s*\(')
    out = []
    for path in sorted((ROOT / 'App').rglob('*.swift')):
        rel = path.relative_to(ROOT).as_posix()
        if 'Fixture' in rel:
            continue
        for match in call.finditer(path.read_text(encoding='utf-8')):
            if names[match.group(1)] != rel:
                out.append(f'{names[match.group(1)]}: {match.group(1)} is now called from {rel}')
    return sorted(set(out))


def load_baseline():
    if not BASELINE.exists():
        return {'allowed': {}, 'baseline': {}}
    data = json.loads(BASELINE.read_text(encoding='utf-8'))
    data.setdefault('allowed', {})
    data.setdefault('baseline', {})
    return data


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('--list', action='store_true', help='print every current hit')
    parser.add_argument('--update', action='store_true', help='lower the baseline to the current tree')
    parser.add_argument('--allow-increase', action='store_true', help='with --update, also raise counts')
    args = parser.parse_args()

    data = load_baseline()
    allowed = data['allowed']
    baseline = data['baseline']
    found = scan()

    failures = []
    totals = {k: 0 for k in KINDS}
    allowed_totals = {k: 0 for k in KINDS}
    current = {}
    for rel, hits in sorted(found.items()):
        file_allowed = allowed.get(rel, {})
        kept = [h for h in hits if h[1] not in file_allowed]
        for h in hits:
            if h[1] in file_allowed:
                allowed_totals[h[1]] += 1
        if args.list:
            for number, kind, code in hits:
                tag = ' (allowed)' if kind in file_allowed else ''
                print(f'{rel}:{number}: {kind}{tag}: {code[:160]}')
        c = counts(kept)
        if c:
            current[rel] = c
        for kind, n in c.items():
            totals[kind] += n
            limit = baseline.get(rel, {}).get(kind, 0)
            if n > limit:
                lines = [f'{rel}:{num}: {code[:160]}' for num, k, code in kept if k == kind]
                failures.append((rel, kind, n, limit, lines))

    stale = []
    for rel, kinds in sorted(allowed.items()):
        present = {kind for _, kind, _ in found.get(rel, [])}
        for kind in kinds:
            if kind not in present:
                stale.append(f'{rel}: {kind}')

    mounted = mounted_unmounted(allowed)

    below = 0
    for rel, kinds in baseline.items():
        for kind, limit in kinds.items():
            if current.get(rel, {}).get(kind, 0) < limit:
                below += 1

    if args.update:
        new = {}
        for rel in sorted(set(baseline) | set(current)):
            row = {}
            for kind in KINDS:
                now = current.get(rel, {}).get(kind, 0)
                was = baseline.get(rel, {}).get(kind, 0)
                value = now if args.allow_increase else min(now, was)
                if value:
                    row[kind] = value
            if row:
                new[rel] = row
        for row in stale:
            rel, kind = row.split(': ', 1)
            allowed.get(rel, {}).pop(kind, None)
            if rel in allowed and not allowed[rel]:
                del allowed[rel]
        data['baseline'] = new
        BASELINE.write_text(json.dumps(data, ensure_ascii=False, indent=2, sort_keys=True) + '\n', encoding='utf-8')
        print(f'updated {BASELINE.relative_to(ROOT)}: {sum(sum(r.values()) for r in new.values())} baselined hits')
        if not args.allow_increase and failures:
            print('note: new violations were not baselined (use --allow-increase only after review)')
        return 0 if args.allow_increase or not failures else 1

    summary = ', '.join(f'{k} {totals[k]}' for k in KINDS)
    allowed_summary = sum(allowed_totals.values())
    if mounted:
        print('FAIL design consistency: an "unmounted internal screen" is now mounted; convert its chrome to the')
        print('design system (status words -> CYStatusChip) and remove its "allowed" entry:')
        for row in mounted:
            print(f'  {row}')
        return 1
    if stale and not failures:
        print('FAIL design consistency: stale "allowed" entries (no hit left; remove them from the baseline):')
        for row in stale:
            print(f'  {row}')
        return 1
    if failures:
        print('FAIL design consistency: new violations of the one design system (owner rule 2):')
        for rel, kind, n, limit, lines in failures:
            print(f'  {rel}: {kind} {n} > baseline {limit}')
            for line in lines[:8]:
                print(f'    {line}')
        print('Use Dynamic Type text styles / .cyText(_:), the system letter spacing, cyRootHeader / cyPageTitle,')
        print('the system navigation bar and semantic colours. Intentional chrome goes in "allowed" with a reason.')
        return 1
    print(f'PASS design consistency: {summary}; {allowed_summary} allowed hit(s); '
          f'{below} count(s) below baseline (run --update to ratchet down)')
    return 0


if __name__ == '__main__':
    sys.exit(main())
