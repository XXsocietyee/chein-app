# G11-ds-core: the one design system

Branch `parity/g11-ds`, from `origin/parity/g1-integration`. Spec `docs/design-ref/DESIGN-SYSTEM.md` (on `parity/g1-briefs`). Usage guide: `docs/design-system.md`.

## 1. API v1 (commit `feat(ds): G11 设计系统 API v1`)

| Item | Type / modifier | File | Built on |
|---|---|---|---|
| Scheme roots | `cyPlayerRoot()`, `cyMerchantRoot()` | `CYDS.swift` | `roleTheme(_:)` |
| Colour, spacing, radius, size, type, motion tokens | `CYDS.Tone / Space / Radius / Size / TypeRole / Motion` | `CYDS.swift` | `CYColor.dynamic`, `CYTextStyle` |
| Look scope (theme play only) | `cyThemePlay(_:)`, `cyPlainPlayer()`, `CYDSSurface(look:)` | `CYDS.swift` | `CYThemeLook`, `cyThemeLook(_:)` |
| Button, 3 sizes × 4 kinds | `CYButton`, `CYButtonSize` (`l` / `m` / `s`), `CYButtonVariant` (= `CYButtonKind`), `.buttonStyle(.cy(kind, size))` | `CYDesignComponents.swift`, `CYDSButton.swift` | existing `CYButton` |
| Round glass icon button | `CYGlassIconButton`, `CYGlassIconLabel` | `CYDSButton.swift` | replaces the artwork of `CYGlassLabel` / `CYHeroBackButton` |
| Card | `CYCard`, `.cyCard()` | `CYDesignComponents.swift` | existing |
| Row | `CYRow` (= `CYListRow`) | `CYDSControls.swift`, `CYListRow.swift` | existing |
| Section header | `CYSectionHeader` | `CYDesignComponents.swift` | existing |
| Chip / segmented | `CYChip` (= `CYFilterChip`), `CYChipRow`, `CYSegmented` | `CYChipRow.swift`, `CYDSControls.swift` | existing chip; segmented is new |
| Sheet | `CYSheet` (hug or peek / half / full, grab bar, title + ✕, pinned footer) | `CYDSPopups.swift` | `CYSheetDetent`, `.cySheet(isPresented:)` |
| Pop-up surface per look | `CYPopSurface`, `.cyPopSurface()` | `CYDSPopups.swift` | `CYLookShape` |
| Modal | `CYModalPanel` + `.cyModal(...)`; `CYModal` confirm preset | `CYDSPopups.swift`, `CYSheetModal.swift` | existing `CYModal` |
| Empty state | `CYEmptyState` (owner illustration through `CYEmptyIllustration`) | `CYStates.swift` | existing |
| Skeleton | `CYSkeleton` | `CYSkeleton.swift` | existing |
| Toast | `CYToast` (= `CYToastPill`), `.cyToast(...)` incl. undo | `CYSharedStates.swift` | existing |
| Page templates | `cyPageL1`, `cyPageL2`, `cyPageL2Overlay`, `cyPageL3`, `cyPinnedPrimary` | `CYDSPageTemplates.swift` | `cyRootHeader`, `cyPushedChrome`, `cyHeroChrome`, `CYFooterBar` |

No parallel kit: only `CYDS*.swift` (5 files) are new; everything else is the existing type under its existing name.

## 2. Shared components moved onto it

| Component | Before | After |
|---|---|---|
| `CYButton`, `CY{Primary,Secondary,Ghost,Destructive}ButtonStyle` | hosted system `.borderedProminent` / `.bordered` / `.borderless` | `CYDSButtonBody`, 52 / 44 / 32 pill |
| `CYPillButton`, `CYPillButtonStyle`, `CYNativeButtonChrome` (511 call sites) | system buttons, `.controlSize(.large)` | same implementation; L, or M when `compact` |
| `CYLookButtonStyle` | its own drawing | same implementation (look from the environment) |
| `CYFilterChip` / `CYChipRow` | system capsule buttons | S pill |
| `CYEmptyState` action, `CYStateActionButton`, `CYSignInRequiredState` | system buttons | M button |
| `CYConfirmSheet` buttons | system buttons, danger tint | M primary / secondary / destructive |
| `CYSectionHeader` | `.headline` title, borderless action | small grey caps, text S action |
| `CYCard` / `cyCardSurface` | system grouped background, radius 12 | `CYDSSurface.card`, radius 16, look-aware |
| `CYToastPill` | system secondary background | raised pill |
| `CYGlassLabel` (`CYGlassButton`), `CYHeroBackButton` | plain system-background circle / 32 pt circle | `CYGlassIconLabel`, 44 pt material |
| `CYModal`, `CYSheetContainer` | palette panel + shadow; system drag indicator, `xmark.circle.fill` | `CYPopSurface`, drawn grab bar, `CYPopCloseButton` |
| `CYListRow` | system row height | at least 52 pt |

Duplicate styles removed: the system-button host inside `CYDesignComponents.swift`, the system chrome inside `CYPillButton.swift`, the separate look-button drawing in `CYThemeLook.swift`. The old type names stay as thin names over the one implementation so the 600+ call sites keep compiling; screen lanes replace them with `CYButton` as they migrate.

## 3. Roots

| Root | Before | After |
|---|---|---|
| Player (`roleTheme(.player)`, `QuestifyApp.swift`) | `preferredColorScheme(.dark)` on the root presentation only; sheets and covers followed the device; accent = system blue | dark for the whole window (`overrideUserInterfaceStyle` set by the outermost role root), `colorScheme` environment forced; accent white |
| Merchant (`roleTheme(.merchant)`, `SessionMerchantRootContainerView`) | same mechanism, light at the root only | light for the whole window; accent black |
| `roleThemedPresentation()` | theme domain only | also re-asserts the role scheme on the sheet |

`CYDomainPalette` brand / selection / primary-action / selected-tab colours are the neutral tokens again (`#F8F8F8` dark, black light) instead of `systemBlue`. `ThemeDomain.forcedColorScheme` is unchanged (nil for player / merchant): the palette still resolves from the trait, and the trait is now forced by the root.

## 4. Lint (`tools/check_design_lint.py`)

New G11 part with `tools/design_lint_baseline.json` (one file per line; may only go down; `--report <prefix>`, `--update`).

| Kind | On the tree now | Files |
|---|---|---|
| system button style (`.borderedProminent` / `.bordered` / `.borderless`, `.buttonBorderShape`, `.controlSize`) | 2041 | |
| custom button style (page-level `ButtonStyle`) | 4 | |
| light background in a player view | 19 | |
| Total | 2064 | 551 |

Raw hex colours, fixed font sizes and violet outside `App/DesignSystem` stay at zero with an empty allowlist (unchanged part 1). Raw `Color(red:)` and raw radius are already at zero in `tools/check_design_consistency.py`.

## 5. Checks run here

| Check | Result |
|---|---|
| `python3 tools/check_design_lint.py` | PASS (part 1: 0; G11: at baseline; typography ratchet PASS) |
| `python3 tools/check_design_consistency.py` | PASS. Two `allowed` entries added with reasons: look letter spacing in `CYDSButton.swift`, caps in `CYSectionHeader` |
| `python3 tools/generate_project.py` | regenerated, the 5 new sources registered |
| `python3 tools/check_scaffold.py` | PASS (exit 0) |
| `python3 -B tools/current_ci.py refresh --base 24bc3b29… --required-since 2c2b9d74…`, then `check` | `CURRENT_LEDGER_WRITTEN`, `PASS_CURRENT_SOURCE_LEDGER` |
| `python3 -B -m unittest tools.tests.test_current_ci tools.tests.test_current_native tools.tests.test_export_current_ui_audit` + the two design-system contract checks | 108 tests OK |
| `tools.tests.test_release_prep`, `tools.tests.test_swift_source_basenames` | 4 failures, the same 4 without this lane's changes (temp copies miss `Config/*.xcconfig` in this container) |
| `Tests/ContractChecks/test_accessibility_hardening_wave.py` | 1 failure not from this lane (`PlayerGapViews.swift` pasteboard) |
| Swift build, unit tests, screenshots | **Not run** (no macOS / Xcode here, and no CI workflow triggers on this branch) |

## 6. Not done / open

| Item | Why |
|---|---|
| Swift compile and the two updated unit-test files (`DesignR1FoundationTests`, `DesignSystemTokenMappingTests`) | Needs the lead's CI or a parity-shots run on this branch. The API was written with short expressions and reviewed by hand only. |
| ~2,000 system-styled buttons in screens | Screen lanes. Until migrated, a `.borderedProminent` button in the dark player shell is a white label on the white accent, and a `Toggle` on the player side needs an explicit tint. |
| Mini-program component files (`components/cy/*`) | `chengyinhub-xcx` is outside this session's repository scope, so the templates are derived from the native ports that already cite those files and from `docs/design-ref/`. The table in `docs/design-system.md` names the MP paths from the spec. |
| `CYSheet` hug height | Measured after the first layout; the sheet opens at the medium detent for one frame when its content is not yet measured. |
| Sheet timings | System sheets use the system presentation animation; the 260 / 300 / 340 ms values are in `CYDS.Motion` for in-view overlays (modal and toast use them). |
| PAPER / SURVIVAL surfaces | Drawn procedurally (fibre grain, rust corners); no texture assets were added. |
| `CYRadius.card` | Still 12 for old call sites; the card surface is 16. Changing the token moves about 100 screens and belongs to the screen lanes' sweep. |
| Editor pages (`themeDomain(.topicEditor)`) inside the player shell | Now dark with the rest of the player window. Owner call if the editor should be a light island. |

## 7. v2: owner verdicts (DESIGN-SYSTEM.md §6, commit `feat(ds): G11 设计系统 v2（业主审阅）`)

Section 6 overrides the rules above. Sections 1 to 6 of this document describe v1; where they differ, this section is current.

| # | Verdict | What changed | File |
|---|---|---|---|
| 1 | One button size, 52 pt | `CYButtonSize` has one case; `.m` / `.s` / `.md` / `.sm` / `.xs` and every `size:` argument draw 52. `.text` (= `.link`) is the blue text link without underline. New `CYTextPill` for the small grey top-right text action | `CYDesignComponents.swift`, `CYDSButton.swift` |
| 2 | Native glass | `.cyGlass(in:)`: `.glassEffect()` on iOS 26, `.ultraThinMaterial` before, solid under Reduce Transparency. Used by `CYGlassIconLabel`, the tab bar capsules and the STARDUST surface. The drawn rim and sheen are gone | `CYDS.swift` |
| 3 | Floating page primary | `cyFloatingPrimary { }`: no bar, gradient or background (`cyPinnedPrimary` is the same thing under its v1 name) | `CYDSPageTemplates.swift` |
| 4 | Floating sheets, no ✕ | `CYSheet` and `CYOptionSheet` are a card inset 10 pt from the sides and bottom, radius 32, grab bar, centred title. `CYOptionSheet` got a Cancel button in place of the ✕ | `CYDSPopups.swift`, `CYSheetModal.swift` |
| 5 | Chips carry an icon | `CYChip` / `CYFilterChip` require `systemImage`; `CYChipRow` takes `icon:` | `CYChipRow.swift` |
| 6 | Photo card | New `CYPhotoCard`: caption on a blur that ramps toward the bottom | `CYDSPhotoCard.swift` |
| 7 | Theme surfaces without strokes | No stroke on look cards, pop-ups or buttons. PAPER: yellowed ground, stains, fibres, deckle edges, corner curl with a soft shadow. SURVIVAL: flat metallic gradient with fine brush lines, no rust. CYBER: panel colour, cut corners, one short neon bar | `CYDSPopups.swift`, `CYThemeLook.swift`, `CYDSButton.swift` |
| 8 | Capsule tab bar | `CYPlayerTabBar` (首页 · 漫游 · 俱乐部 and the avatar, which opens into 频道 · 发布 · 我的) and `CYCapsuleTabRow` (merchant, five tabs, light). Mounted on the player root (`QuestifyApp.swift`) and the merchant root (`HomeSearchTabParityViews.swift`); the system `TabView` stays underneath with its bar hidden | `CYDSTabBar.swift` |

Choices made here:

| Choice | Detail |
|---|---|
| 频道 destination | No 频道 tab or root exists. It opens the existing square / channel browser `SessionSquareBrowserView` (MP `pages/square/list`, the screen Home already pushes as 动态) in a full-screen cover with its own 关闭. No new screen. The label is the existing key `messaging.segment.channels`. The other candidate was the message inbox (`MessagingHomeView`), which lists channel conversations |
| 发布 and 我的 | Still the `RootTab.publish` and `RootTab.mine` tabs of the same `TabView`; only the way to reach them changed |
| Tab icons | Player: the SF Symbols the system bar used (`nativeSystemImage`). Merchant: its existing tab art (`CYDomainTabIcons`) |
| Chip icons for old call sites | Placeholders from `CYChipIcons` in `GlobalSearchView`, `HomeFeedView`, the slot chips and `CYTabs` chip mode |
| Text link inside theme play | Takes the look's accent, not the player blue |
| `CYSheetContainer` (12 call sites) | Floats like `CYSheet` but keeps its ✕, because its call sites and identifiers rely on it |
| Empty-state and toast actions | 52 pt at their own width (not full width) inside the system empty-state layout; the toast undo is a text link |

Lint v2: three more kinds in `tools/check_design_lint.py`, in the same per-file baseline.

| Kind | On the tree now |
|---|---|
| system button style | 2041 |
| custom button style | 4 |
| light background | 19 |
| button size (removed sizes) | 6 |
| raw material (use `cyGlass`) | 76 |
| footer bar (use `cyFloatingPrimary`) | 10 |
| Total | 2156 in 581 files |

Checks for v2: design lint, design consistency (one more `allowed` entry: the PAPER curl shadow), project generation (7 `CYDS*.swift` sources), scaffold, ledger refresh and check, and the whole `Tests/ContractChecks` suite compared with the previous commit (73 failures before, the same 73 after; one new failure appeared while the tab lines were edited in place and was removed by keeping those lines intact).

Open after v2:

| Item | Why |
|---|---|
| Compile, unit tests, screenshots | Still not run here. The tab bar mount and the floating sheets change the app root and every sheet, so they need a build and a look on a device before the lanes rely on them |
| e2e flows | Maestro flows that tap `rootTabBar.tab.player.2` or `.4` need a tap on `rootTabBar.avatar` first |
| Floating sheet bottom margin | The card sits 10 pt above the bottom safe area, so on a phone with a home indicator the gap to the screen edge is larger than the reference frame |
| Progressive blur | SwiftUI has no public variable-radius blur; the photo card ramps material opacity toward the bottom |
| Liquid Glass | `.glassEffect(.regular, in:)` only; no tint or interactive variant |
| Hug sheets with long lists | A hugging `CYSheet` does not scroll; pass detents for long content |

## 8. v2, native first (DESIGN-SYSTEM.md §7, docs/design-ref/DESIGN-LANGUAGE.md)

Section 7 overrides section 6 where they differ. The hand-drawn floating sheet from section 7 of this document (verdict 4) is gone.

| Item | What changed | File |
|---|---|---|
| `CYSheet` | Wraps the native `.sheet` + `.presentationDetents`. On iOS 26 nothing is drawn (the system sheet is floating inset Liquid Glass); before iOS 26 `.presentationBackground(.regularMaterial)`; PAPER / SURVIVAL / CYBER put the look surface in `presentationBackground`. System drag indicator. Same API, still no ✕ | `CYDSPopups.swift` |
| `CYSheetContainer`, `CYOptionSheet` | Same native surface (`cyNativeSheetSurface()`); the drawn floating card and grab bar are removed | `CYSheetModal.swift` |
| `.cyFullScreen(isPresented:)` | `fullScreenCover` with a glass ✕ at top left | `CYDSPopups.swift` |
| Layered | `CYSheetStack` (a `NavigationStack` inside the sheet); a `.cySheet` from inside a sheet is the system's own stacking | `CYDSPopups.swift` |
| Zoom | `cyZoomSource` / `cyZoomDestination` over the existing `cyHeroSource` / `cyHeroDestination` (`matchedTransitionSource` + `.navigationTransition(.zoom)`, iOS 18+) | `CYDSPopups.swift`, `CYMotion.swift` |
| Action list | `.cyOptionDialog` (`confirmationDialog`, destructive roles) and `CYOptionMenu` (`Menu`). `CYOptionSheet` stays for its 9 call sites and is a lint kind | `CYDSPopups.swift` |
| Progressive blur | `CYProgressiveBlur`: three blurred copies of the photo under gradient masks plus a soft darkening. Default in `CYPhotoCard` and in the shared `CYImageCard` (15 call sites), replacing its black gradient | `CYDSPhotoCard.swift`, `CYImageCard.swift` |
| Tab-bar morph | `CYGlassMorphContainer` (`GlassEffectContainer`) around both capsules and `glassEffectID` on each, iOS 26 only; a spring on the capsule sizes before that | `CYDS.swift`, `CYDSTabBar.swift` |

Lint: one more kind, `option sheet` (`CYOptionSheet(` outside the design system).

Open after this step:

| Item | Why |
|---|---|
| iOS 26 calls not compiled | `GlassEffectContainer(spacing:)` and `glassEffectID(_:in:)` have no earlier use in the repo to check against (only `glassEffect(_:in:)` does). They are behind `#available(iOS 26.0, *)` but still have to compile with the SDK |
| Progressive blur cost | Each card draws its photo four times (one sharp, three blurred). Fine for a shelf; a long feed should be profiled |
| Tab bar | It is still our capsules over a hidden system bar, because the avatar → 频道 · 发布 · 我的 layout is not something the system `TabView` bar can express. On iOS 26 the capsules are native glass |
| Section 7 items that are screens, not components | Theme entry page (full-bleed photo, layered carousel), edge glow, confetti, the 3D badge and the playful offline state belong to the screen and motion lanes |

STATUS: DONE, NOT COMPILED - v1 (API, shared components, forced roots, lint, guide) and v2 (owner verdicts §6: one 52 pt button size, blue text link, grey text pill, native glass, floating primary, floating sheets without ✕, chips with icons, photo card, strokeless theme surfaces with new PAPER / SURVIVAL / CYBER, capsule tab bars on both roots) are pushed, followed by the native-first update (§7: native sheets, `.cyFullScreen`, layered sheets, zoom, native action lists, progressive blur on every photo card, glass morph on the tab bar). 频道 opens the existing square browser. Python gates pass; the contract-check suite has the same 73 failures as before this lane's v2. Unverified: Swift compile, unit tests, screenshots and e2e (no macOS here, no CI on this branch); the tab bar and floating sheets in particular need a device check.
