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

STATUS: DONE, NOT COMPILED - API v1 is pushed under the agreed commit message; shared buttons, chips, cards, headers, toasts, state actions, modal and sheet surfaces draw through one implementation; the player root is forced dark and the merchant root forced light for the whole window; the lint has the G11 rules with a per-file baseline (2,064 hits in 551 files to burn down); `docs/design-system.md` has a sample per component and the template table. Python gates pass. Unverified: Swift compile, unit tests and screenshots (no macOS here, no CI on this branch).
