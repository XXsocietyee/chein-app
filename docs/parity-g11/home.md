# G11-home: home, search, topic, activity, tickets and orders on the design system

Branch `parity/g11-home`, from `origin/parity/g11-ds` (`74c868fba`, has `feat(ds): G11 设计系统 API v1`). Spec `docs/design-ref/DESIGN-SYSTEM.md` (on `parity/g1-briefs`), usage guide `docs/design-system.md`. Content, copy, flows and accessibility identifiers are unchanged; this lane changes the system the screens draw with. No new pages.

## 1. Screens

Lint count = G11 hits of `tools/check_design_lint.py` (system button style, custom button style, light background) in the screen's files, before → after.

| Screen | Before | After | Lint count |
|---|---|---|---|
| Home / discover | System `.borderedProminent` / `.bordered` / `.borderless` buttons with `.controlSize`; white capsule on the continue banner; bordered circle share key | DS buttons (`.cy` primary / secondary / text, L for page actions, M in cards and states, S for chips); banner capsule on `CYDS.Tone.accent`; share key is `CYGlassIconLabel`; state actions in `CYStateActions` | 37 → 0 |
| Search (global search, search map, results sheet, offline banner) | System bordered buttons and capsule border shapes; category capsules with no selected look | DS buttons; keyword and category chips are DS S pills, the chosen category is the primary kind | 42 → 0 |
| Route / topic detail and preview, 出发前 | System buttons; five system `.alert`s for confirm / result on topic detail; red-tinted bordered heart | DS buttons (bottom bar and paywall L, cards M, row links text S); the five alerts are `CYModal` in `.cyModalOverlay` with pinned buttons and the same copy and ids; heart is the destructive S kind | 64 → 0 |
| Activity list / detail / sign-up | System buttons; borderless avatar and registrant row buttons | DS buttons; avatar and registrant rows are plain row taps | 20 → 0 |
| Ticket wallet | System buttons; white scan tiles (`.background(.white)`) | DS buttons (present / play L, states M in `CYStateActions`); scan tiles on `CYDS.Tone.accent` | 27 → 0 |
| Orders (list, detail, pass preview, meeting point, bundle summary) | System buttons, red-tinted prominent confirm, bordered / prominent filter pills | DS buttons (pinned review action L, destructive kind for the red confirms, filter pills S primary / secondary) | 34 → 0 |
| Tab bar | `CYDomainTabBar` in `App/DesignSystem` (moved by ds-core); the consumer / merchant mode switch and the publish button used tinted system buttons | Mode switch is DS M buttons, the active mode is the primary kind; publish button is the DS primary M | counted under Home |
| **Total, 52 files** | | | **224 → 0** |

Repository totals after this lane: system button style 2041 → 1820, light background 19 → 16, custom button style 4 (none in this lane's files). `tools/design_lint_baseline.json` is ratcheted with `--update`.

## 2. Mapping used

| Was | Now |
|---|---|
| `.borderedProminent` | `.buttonStyle(.cy(.primary, size))` |
| `.bordered` | `.cy(.secondary, size)` |
| `.borderless` on a text link | `.cy(.text, .s, fullWidth: false)` |
| `.borderless` on a custom row / avatar / menu label | `.buttonStyle(.plain)` (the label keeps its own drawing) |
| `.borderedProminent` / `.bordered` + `.tint(.red)`, `Button(role: .destructive)` | `.cy(.destructive, size)` |
| `.controlSize(.large)` | L (52 pt) for a page or sheet primary and the pinned bar; M (44 pt) in cards and state actions |
| `.controlSize(.small)`, capsule chips, filter pills | S (32 pt, 44 pt touch target) |
| `.buttonBorderShape(.capsule)` | removed (the DS button is a pill) |
| `.buttonBorderShape(.circle)` share key | `CYGlassIconLabel` |
| Label already `.frame(maxWidth: .infinity)` | full-width DS button; otherwise `fullWidth: false`, so the layout keeps its width |
| `ContentUnavailableView` actions with `.controlSize(.large)` | `CYStateActions { … }` with DS M buttons (10 states) |
| `.background(.white)` / `Color.white` capsule and scan tiles | `CYDS.Tone.accent` with `CYDS.Tone.onAccent` |
| Topic detail: 5 system `.alert`s (result, 转为正式主题, 移交给俱乐部承接, 已移交, 还差姓名和手机号) | `CYModal` in `.cyModalOverlay`, buttons pinned, same titles, messages, button copy and identifiers; the confirm shows the DS loading state while the request runs |

## 3. Checks run here

| Check | Result |
|---|---|
| `python3 tools/check_design_lint.py` | PASS; 0 hits in this lane's files; baseline ratcheted |
| `python3 tools/check_design_consistency.py` | PASS, 0 below baseline |
| 105 `Tests/ContractChecks` modules that name a changed file, on this tree and on `parity/g11-ds` | No failure that the base does not have. 3 tests pinned the old system styles and now pin the DS styles (`test_home_city_location_consent`, `test_accessibility_hardening_wave` filter chip, `test_global_chrome_domain_contract` order review bar). `test_global_search_category_recovery` pins the SHA-256 of `GlobalSearchView.swift` and `SearchMapExplorerView.swift`; both pins were already stale on `parity/g11-ds` and are re-pinned to this tree. |
| `tools/check_contextual_flows.py`, `tools/check_ticket_pending_order_navigation.py`, `tools.tests.test_home_composition` | Fail here and on `parity/g11-ds` in the same way (not from this lane) |
| `python3 -B tools/current_ci.py refresh --base 24bc3b29… --required-since 2c2b9d74…`, then `check` | `CURRENT_LEDGER_WRITTEN`, `PASS_CURRENT_SOURCE_LEDGER` |
| Swift build, unit tests, UI tests, ParityShots screenshots | **Not run.** No macOS / Xcode in this container. Every change is a modifier swap or a short expression, reviewed by hand only. |

## 4. Not done / open

| Item | Why |
|---|---|
| Compile and screenshot proof | Needs the lead's CI or a parity-shots run on this branch. The riskiest edits to compile are the five `CYModal` call sites in `TopicDetailView.swift` and the `CYStateActions` wrappers. |
| `HomeCityLocationConsentHost` 去设置 `.alert` | Pinned by `test_mp_nav_home_city_settings.py`; left as the system alert. |
| `TopicUnlikeControls` and `SearchRoutePreviewView` `.confirmationDialog` | Driven by `TopicUnlikeFlowTests` (UI test) and the walking-navigation contracts; left as the system action sheet. `CYOptionSheet` is the target. |
| `TopicCreatorToolsView` rename `.alert` with a text field | Creator tool; a form sheet belongs with the editor lane. |
| `ContentUnavailableView` states (79) and system `ProgressView` loaders (12) in these screens | `check_design_consistency.py` treats `ContentUnavailableView` + `CYStateActions` as the one state pattern, so they stay; moving them to `CYEmptyState` / `CYSkeleton` is a layout change that needs screenshots. |
| `.font(.footnote)`-style Dynamic Type calls (about 470) | Allowed by the typography ratchet; not moved to `.cyText` in this pass. |
| `.cyPageL1` / `.cyPageL2` templates | These screens still use `cyRootHeader` / `cyPushedChrome` / `cyPageTitle` directly (the pieces the templates are built from). |
| Selected look on search category chips | New: the chosen category now draws as the primary kind. Before it carried only the accessibility selected trait. |
| `tools/design_lint_baseline.json`, `tools/current_ci_manifest.json` | Every G11 lane rewrites them. On merge, take either side and re-run `check_design_lint.py --update` and the ledger refresh. |
| Mini-program source | The `chengyin` checkout was not needed: no content, copy or flow changed. |

## 5. Round 2 (owner rules §6, 2026-12-01)

Section 6 of `DESIGN-SYSTEM.md` overrides the earlier rules. `feat(ds): G11 设计系统 v2` was **not on `origin/parity/g11-ds`** during this round (polled every 45 s for 30 min; head stayed `74c868fba`), so only the rule that needs no new component is applied.

| §6 rule | Done | Where it applies in this lane | Lint |
|---|---|---|---|
| 1. One button size (52) | **Yes** for buttons: 89 M buttons → L in the 52 files. **No** for the 10 text links (`.cy(.text, .s)`, need the blue link kind) and the 9 S pills (chips / small utility actions, need the v2 chip and grey pill) | all screens | 0 |
| 2. Native glass | No (v2) | share key on template detail (`CYGlassIconLabel` already, so it follows the component) | 0 |
| 3. Floating page primary, nothing behind | No (v2) | topic action bar (`TopicXcxActionBar`, `.bar` material), order review bar, template deck preview bar, self-play checkout bar; 8 bottom insets in all | 0 |
| 4. Floating inset sheets, no ✕ | No (v2) | about 20 sheets with a Close / Cancel toolbar item (ticket pass, wallet, session selection, search filter and results, order review, club transfer picker, …); several ids are used by UI tests | 0 |
| 5. Filter chips with icons | No (v2) | search category chips (already icon + name), order filter pills and the order filter picker (no icon yet) | 0 |
| 6. Photo cards on progressive blur | No (v2) | ticket pass art band (`E1TicketCard`, black gradient); home and wallet cards carry no text on the photo | 0 |
| 9. Tab bar | No (v2) | `CYDomainTabBar` lives in `App/DesignSystem` | 0 |

## STATUS

G11-home: **round 1 done (lint 224 → 0 in 52 files); round 2 blocked on DS v2.** One button size is applied and pushed. Rules 2–6 and 9 of §6 wait for `feat(ds): G11 设计系统 v2` on `parity/g11-ds`: merge it, then apply them with the DS components. Nothing on this branch has been compiled or screenshotted. Not merged.
