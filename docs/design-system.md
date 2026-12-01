# 城瘾 iOS design system: usage guide (G11)

Spec: `docs/design-ref/DESIGN-SYSTEM.md` (branch `parity/g1-briefs`). Code: `App/DesignSystem`. Lint: `tools/check_design_lint.py`.
One implementation per component. If a screen needs something that is not here, add it to `App/DesignSystem`, not to the screen.

## 1. Two worlds

| World | Root | Scheme | Colours |
|---|---|---|---|
| Player app (everything outside theme play) | `.cyPlayerRoot()` (= `.roleTheme(.player)`) | always dark, sheets included | `CYDS.Tone` |
| Merchant side | `.cyMerchantRoot()` (= `.roleTheme(.merchant)`) | always light | `CYDS.Tone` (light values), same shapes |
| Theme play (story reader, station sheet, games, HUD, in-play pop-ups) | `.cyThemePlay(look)` | the look's | route look only (`CYThemeLook`) |

The outermost role root sets the window's interface style, so a sheet or cover never follows the device appearance.

```swift
PlayerTabs().cyPlayerRoot()                 // app shell
PlayStage().cyThemePlay(session.look)       // enter theme play: DS components take the look
SettlementView().cyPlainPlayer()            // shown from play, but plain player black
```

Settlement, ranking, rating, share, passport, wallet and collection are plain player black: put `.cyPlainPlayer()` on their root when they are presented from inside play (sheets inherit the presenter's environment).

## 2. Tokens

| Token | Player (dark) | Merchant (light) |
|---|---|---|
| `CYDS.Tone.bg` | `#000000` | `#F2F2F7` |
| `CYDS.Tone.card` | `#1C1C1E` | `#FFFFFF` |
| `CYDS.Tone.raised` | `#2C2C2E` | `#E5E5EA` |
| `CYDS.Tone.hairline` | `#38383A` | `#C6C6C8` |
| `CYDS.Tone.text` | `#FFFFFF` | `#000000` |
| `CYDS.Tone.text2` | `#8E8E93` | `#6C6C70` |
| `CYDS.Tone.text3` (decorative only) | `#636366` | `#8E8E93` |
| `CYDS.Tone.accent` / `onAccent` | white / black | black / white |
| `CYDS.Tone.danger` | `#FF453A` | `#D70015` |

Colour appears only in photos, medals and data. A component that must also work inside theme play reads `CYDSSurface(look:)` instead of `CYDS.Tone`:

```swift
@Environment(\.cyThemeLook) private var look
var body: some View {
    let surface = CYDSSurface(look: look)        // scheme tokens, or the route look in theme play
    Text("...").foregroundStyle(surface.text2)
}
```

Spacing `CYDS.Space` (4 pt grid: `x1` 4, `x2` 8, `x3` 12, `x4` 16, `x5` 20, `x6` 24, `x8` 32, `pageX` 16, `section` 24). Radius `CYDS.Radius` (`card` 16, `inner` 12, `sheet` 24, `pill`). Sizes `CYDS.Size` (buttons 52 / 44 / 32, glass icon 44, touch 44, row 52).

Type: the scale is `CYTextStyle`, applied with `.cyText(_:)`. No ad-hoc sizes.

| Role | Style | Use |
|---|---|---|
| Large title 34 bold | `.display` (`.cyLargeTitle()`) | big left-aligned page title |
| Title | `.pageTitle` | an object's name in content |
| Sheet / modal title | `.sheetTitle` | |
| Headline | `.cardTitle` | card and row headline |
| Body | `.body` | reading text |
| Callout | `.bodyCompact` | row value, subtitle |
| Label | `.label` | chip, segmented, field label |
| Footnote | `.meta` | meta line |
| Caption | `.caption` | section header, badge |
| Stat number | `.cyStat(.hero / .large / .medium)` | bold italic digits |

```swift
Text("今日路线").cyLargeTitle()
Text("12.4").cyStat(.large)
Text("公里").cyText(.meta).foregroundStyle(CYDS.Tone.text2)
```

Story body keeps the single story font (Song) with `[手写]` paragraphs in Long Cang; that is the story reader's own code, not a UI style.

## 3. Components

### Button: `CYButton`, 3 sizes × 4 kinds

Sizes `.l` 52 pt, `.m` 44 pt, `.s` 32 pt. Kinds `.primary`, `.secondary`, `.destructive`, `.text`. Pill-shaped; in theme play the look's radius and cut. Full-width L for the page primary, M in sheets and cards, S in rows and chips.

```swift
CYButton("出发", action: start)                                       // primary, L, full width
CYButton("稍后再说", variant: .secondary, size: .m, action: later)
CYButton("删除", variant: .destructive, size: .m, action: remove)
CYButton("查看全部", variant: .text, size: .s, isFullWidth: false, action: showAll)
CYButton("提交", isLoading: sending, action: submit)

NavigationLink(value: route) { Text("详情") }
    .buttonStyle(.cy(.secondary, .m))                                 // a control that is not a Button
```

`CYPillButton`, `CYPrimaryButtonStyle` / `CYSecondaryButtonStyle` / `CYGhostButtonStyle` / `CYDestructiveButtonStyle`, `CYPillButtonStyle` and `CYLookButtonStyle` are older names that now draw through the same implementation (`CYDSButtonStyle`). The names `.md` / `.sm` / `.xs` and `.ghost` / `.danger` map to `.l` / `.m` / `.s` and `.text` / `.destructive`. New code uses `CYButton`.

Do not use `.buttonStyle(.borderedProminent / .bordered / .borderless)`, `.controlSize(…)` or a page-level `ButtonStyle`: the lint fails on new ones.

### Round glass icon button: `CYGlassIconButton`

44 pt material circle for close / more / share over photos and maps, and the top-right actions of a first-level page.

```swift
CYGlassIconButton(systemImage: "square.and.arrow.up", label: "action.share", action: share)
CYGlassIconButton.close { dismiss() }
Menu { items } label: { CYGlassIconLabel(systemImage: "ellipsis") }
CYHeroBackButton()                                                    // glass back over a hero
```

### Card: `CYCard` / `.cyCard()`

16 pt radius, grouped-inset, card colour; the look's card in theme play.

```swift
CYCard { VStack(alignment: .leading) { title; detail } }
content.cyCard()
```

### Row: `CYRow` (= `CYListRow`)

Label / value with chevron, optional leading icon and meta line, at least 52 pt.

```swift
CYRow("钱包", meta: "余额与优惠券", trailing: .valueChevron("¥128.50")) { CYRowIcon(systemImage: "creditcard") }
CYRow("订单", trailing: .value("—"))
CYRow("退出登录", trailing: .none).danger()
```

### Section header: `CYSectionHeader`

Small grey caps, optional subtitle and one text action.

```swift
CYSectionHeader("附近路线", actionTitle: "action.seeAll", action: showAll)
```

### Chip and segmented: `CYChip`, `CYChipRow`, `CYSegmented`, `CYTabs`

```swift
CYChip("美食", isSelected: filter == .food) { filter = .food }
CYChipRow(allTitle: "全部", items: categories, selection: $categoryID) { $0.name }
CYSegmented([CYSegment(Mode.list, "列表"), CYSegment(Mode.map, "地图")], selection: $mode)
```

`CYTabs` (underline / indicator tabs, MP `cy-tabs`) stays the tab strip of a page.

### Bottom sheet: `CYSheet` (MP `cy-sheet`)

Grab bar, title + ✕, body, buttons pinned at the bottom. It hugs its content by default; pass detents only when the content changes height. Present it with `.cySheet(isPresented:)`.

```swift
.cySheet(isPresented: $confirming) {
    CYSheet("确认报名") {
        Text("报名后可在门票中查看。").cyText(.body)
    } footer: {
        VStack(spacing: CYDS.Space.x2) {
            CYButton("确认", size: .m, action: join)
            CYButton("取消", variant: .secondary, size: .m) { confirming = false }
        }
    }
}

CYSheet("筛选", detents: [.half, .full]) { FilterList() } footer: { CYButton("完成", size: .m, action: apply) }
```

Stacked sheets behave like Apple's (the parent recedes); drill-down inside a sheet uses a `NavigationStack`. Inside `cyThemePlay` the same `CYSheet` takes the look surface: STARDUST transparent jelly glass (almost transparent, light blur, bright 1 pt rim, one diagonal sheen), PAPER paper, SURVIVAL plate, CYBER cut panel.

### Centred modal: `CYModalPanel`, `CYModal` (MP `cy-modal`)

At most 60 % of the screen height, buttons pinned.

```swift
.cyModal(isPresented: showRules, onDismiss: { showRules = false }) {
    CYModalPanel("规则", onClose: { showRules = false }) {
        Text(rules).cyText(.body)
    } footer: {
        CYButton("知道了", size: .m) { showRules = false }
    }
}

.cyModalOverlay(isPresented: deleting) {                              // confirm preset
    CYModal(title: "删除这条动态？", message: "删除后无法恢复。", confirmTitle: "删除",
            isDestructive: true, onCancel: { deleting = false }, onConfirm: remove)
}
```

### Option sheet: `CYOptionSheet` (MP `cy-option-sheet`)

Action list; destructive items (删除 / 移出 / 退出 / 注销 / 撤回 / 拉黑 …) are red. See `CYSheetModal.swift` for `CYOptionSheetItem`.

### Toast: `CYToast` via `.cyToast` (MP `cy-toast`)

```swift
.cyToast(message: $toast)
.cyToast(message: $toast, tone: .undoable, undoTitle: "action.undo", onUndo: restore)   // toast.undo
```

### Empty, loading, error, guest

```swift
CYEmptyState(systemImage: "tray", "暂无门票", actionTitle: "去看看", action: browse)     // owner illustration
CYSkeleton(variant: .card)                                                             // same shape as loaded
CYErrorState(onRetry: reload)
CYSignInRequiredState(...)                                                             // guest: login prompt on write
```

## 4. Page templates and pop-ups

MP sources are the paths named in DESIGN-SYSTEM.md §2b (repository `chengyinhub-xcx`).

| Template | MP source file | SwiftUI type | Example screens |
|---|---|---|---|
| L1 first-level page (tab root) | `pages/index`, `pages/template`, `pages/roam`, `pages/member`; custom `tabBar` | `.cyPageL1(tab)` (`cyRootHeader`) | `DiscoveryTemplateBrowserView`, `ClubHomeView`, `AccountView` |
| L2 second-level page (pushed) | `components/cy/cy-nav-bar` | `.cyPageL2("key")` (`cyPushedChrome` + `cyPageTitle`), one `.cyPinnedPrimary { CYButton(…) }` | `ClubPostReferenceView`, `SessionNearbyTeamView` |
| L2 overlay (hero photo / map) | `cy-nav-bar` transparent variant | `.cyPageL2Overlay(heroScrolledAway:)` + `CYHeroBackButton` | `ClubHomeView` hero pages, `CityRoamRootView` |
| L3 full-screen flow / overlay | play, roam live, camera, finish pages | `.cyPageL3(onClose:)` in a `cyFullScreenCover` | `RoamPosterScanView`, `CityClaimFlow` |
| Sheet peek / half / full | `components/cy/cy-sheet` | `CYSheet` | confirmations, filters, station half-sheet |
| Centred modal | `components/cy/cy-modal` | `CYModalPanel`, `CYModal` | rules, destructive confirm |
| Option sheet | `components/cy/cy-option-sheet` | `CYOptionSheet` | `TicketWalletDetailView`, `RoamPOIActions` |
| Toast (+ undo) | `components/cy/cy-toast` | `CYToast` / `.cyToast` | every write result |
| Look pop-up (theme play) | `pages/play/look-tokens.wxss`, game-proto `.gm-pop` | `CYSheet` / `CYModalPanel` inside `.cyThemePlay(look)` (`CYPopSurface`) | in-play pop-ups |
| Tabs | `components/cy/cy-tabs` | `CYTabs`, `CYSegmented` | list filters |
| Empty | `components/cy/cy-empty` | `CYEmptyState` | every empty list |
| Tokens | `style/tokens.wxss`, `app.wxss` | `CYDS`, `CYTextStyle`, `Theme.Generated` | |

Page variants are states of a template: list, grouped detail, form (errors as red text under the field), map + bottom sheet, gallery / feed, empty (owner illustration), loading (skeleton with the loaded shape), error + retry, guest (login prompt on write).

Pop-up timings (`CYDS.Motion`, ms in / out): sheet peek 260 / 200, half 300 / 250, full 340 / 280; modal 220 / 140; toast 220 / 150. One pop-up moves at a time, no bounce. System sheets use the system presentation animation.

## 5. Lint

```
python3 tools/check_design_lint.py                    # check
python3 tools/check_design_lint.py --report App/Roam  # your files, with line numbers
python3 tools/check_design_lint.py --update           # lower the baseline after a sweep
```

It fails on: raw hex colours, fixed font sizes and violet outside `App/DesignSystem` (no allowlist); and, against `tools/design_lint_baseline.json`, on new system button styles (`.borderedProminent` / `.bordered` / `.borderless`, `.buttonBorderShape`, `.controlSize`), page-level `ButtonStyle`s, and light backgrounds or a forced light scheme in player views. The baseline lists the violations on the tree per file and may only go down; migration lanes bring their files to zero. `tools/check_design_consistency.py` keeps the other one-system rules (raw colours, raw radius, hand-made sheets and scrims).

## 6. Migration notes for screen lanes

- Until a screen is migrated, a system `.borderedProminent` button in the dark player shell draws a white label on the white accent. Replace it with `CYButton` / `.buttonStyle(.cy(.primary, .l))` first.
- A `Toggle` takes the accent as its on-colour; on the player side give it `.tint(CYDS.Tone.success)` so the white knob stays visible.
- `CYRadius.card` is still 12 for old call sites; the card surface itself is 16 (`CYDS.Radius.card`).
