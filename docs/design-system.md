# 城瘾 iOS design system: usage guide (G11 v2)

Spec: `docs/design-ref/DESIGN-SYSTEM.md` (branch `parity/g1-briefs`); **sections 6 and 7 (owner, 2026-12-01) override the earlier sections**, and `docs/design-ref/DESIGN-LANGUAGE.md` is the owner's design language. Reference frames: `docs/design-ref/refs-1201/*.jpg`, `refs-1201b/`.

**Native first.** If Apple has the component, use Apple's: its gestures are right and it improves with iOS. Draw something only where there is no native one, and only inside `App/DesignSystem`. Code: `App/DesignSystem`. Lint: `tools/check_design_lint.py`.
One implementation per component. If a screen needs something that is not here, add it to `App/DesignSystem`, not to the screen. The mini-program is the only reference for any screen it has; the black / white / grey colour scheme is the owner's choice.

## What changed in v2 (commit `feat(ds): G11 设计系统 v2（业主审阅）`)

| Rule | v1 | v2 |
|---|---|---|
| Button size | L 52 / M 44 / S 32 | **one size, 52 pt**. `size:` is ignored; `.m` / `.s` / `.md` / `.sm` / `.xs` all draw 52 and the lint flags them |
| Text button | white / grey text | **blue text link**, no underline (`.text`, also `.link`) |
| Small top-right text action | S button | grey pill `CYTextPill` |
| Glass | `.ultraThinMaterial` + drawn rim | Apple's native glass `.cyGlass(in:)` (`.glassEffect()` on iOS 26, material before); no drawn rim or sheen |
| Page primary | pinned bar (`cyPinnedPrimary`) | floats with nothing behind it: `cyFloatingPrimary` |
| Bottom sheet | edge to edge, title + ✕ | the **native sheet** (`.presentationDetents`): floating inset Liquid Glass on iOS 26, a material before; centred title, **no ✕**. Nothing is drawn by hand |
| Full screen | `cyFullScreenCover` | `.cyFullScreen` adds the glass ✕ at top left |
| Layered | none | a sheet on a sheet, or `CYSheetStack` to drill down inside one |
| Action list | sheet with ✕ | native `confirmationDialog` / `Menu`: `.cyOptionDialog`, `CYOptionMenu` |
| Card to detail | `cyHeroSource` / `cyHeroDestination` | also named `cyZoomSource` / `cyZoomDestination` |
| Chip | optional icon | **icon required** |
| Photo card | black gradient | **every** photo card uses the progressive blur (`CYProgressiveBlur`; `CYPhotoCard`, `CYImageCard`) |
| Theme surfaces | hairline strokes, rims | **no strokes**; PAPER aged paper with deckle edges and a corner curl, SURVIVAL minimal brushed metal, CYBER refined |
| Tab bar | system `TabView` bar | two glass capsules (player), one light capsule (merchant); the avatar morph uses `GlassEffectContainer` + `glassEffectID` on iOS 26 |

## 1. Two worlds

| World | Root | Scheme | Colours |
|---|---|---|---|
| Player app (everything outside theme play) | `.cyPlayerRoot()` (= `.roleTheme(.player)`) | always dark, sheets included | `CYDS.Tone` |
| Merchant side | `.cyMerchantRoot()` (= `.roleTheme(.merchant)`) | always light | `CYDS.Tone` (light values), same shapes |
| Theme play (story reader, station sheet, games, HUD, in-play pop-ups) | `.cyThemePlay(look)` | the look's | route look only (`CYThemeLook`) |

```swift
PlayerTabs().cyPlayerRoot()                 // app shell
PlayStage().cyThemePlay(session.look)       // enter theme play: DS components take the look
SettlementView().cyPlainPlayer()            // shown from play, but plain player black
```

Settlement, ranking, rating, share, passport, wallet and collection are plain player black: put `.cyPlainPlayer()` on their root when they are presented from inside play.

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
| `CYDS.Tone.link` | `#0A84FF` | `#007AFF` |
| `CYDS.Tone.danger` | `#FF453A` | `#D70015` |

Colour appears only in photos, medals, data and the blue text link. A component that must also work inside theme play reads `CYDSSurface(look:)` instead of `CYDS.Tone`:

```swift
@Environment(\.cyThemeLook) private var look
var body: some View {
    let surface = CYDSSurface(look: look)        // scheme tokens, or the route look in theme play
    Text("...").foregroundStyle(surface.text2)
}
```

Spacing `CYDS.Space` (4 pt grid: `x1` 4 … `x8` 32, `pageX` 16, `section` 24). Radius `CYDS.Radius` (`card` 16, `inner` 12, `sheet` 24 for the modal, `floatingSheet` 32, `pill`). Sizes `CYDS.Size` (`button` 52, `chip` 32, `control` 44, `glassIcon` 44, `touch` 44, `row` 52, `sheetInset` 10, `tabBar` 56).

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
```

## 3. Components

### Button: `CYButton`, ONE size × 4 kinds

Every button is 52 pt, pill, full width or an equal-width pair. Kinds: `.primary` (white / black), `.secondary` (`#2C2C2E` / white), `.destructive` (red text), `.text` (= `.link`: system blue, no underline, 44 pt touch target). In theme play: the look's radius and cut, no stroke.

```swift
CYButton("出发", action: start)                                       // primary, full width
CYButton("删除", variant: .destructive, action: remove)
CYButton("了解更多", variant: .link, isFullWidth: false, action: learnMore)
HStack(spacing: CYDS.Space.x3) {                                      // equal-width pair
    CYButton("取消", variant: .secondary, action: cancel)
    CYButton("确认", action: confirm)
}
CYButton("提交", isLoading: sending, action: submit)

NavigationLink(value: route) { Text("详情") }
    .buttonStyle(.cy(.secondary))                                     // a control that is not a Button
```

`CYPillButton`, `CYPrimaryButtonStyle` / `CYSecondaryButtonStyle` / `CYGhostButtonStyle` / `CYDestructiveButtonStyle`, `CYPillButtonStyle` and `CYLookButtonStyle` are older names that draw through the same implementation. Old size arguments compile and draw 52 pt; remove them (the lint lists them as `button size`).

Do not use `.buttonStyle(.borderedProminent / .bordered / .borderless)`, `.controlSize(…)` or a page-level `ButtonStyle`.

### Small grey text pill: `CYTextPill`

The top-right text action of a page or sheet header ("清除", "完成").

```swift
.toolbar { ToolbarItem(placement: .primaryAction) { CYTextPill("action.done", action: finish) } }
```

### Glass: `.cyGlass(in:)`, `CYGlassIconButton`

Apple's native glass: `.glassEffect()` on iOS 26, `.ultraThinMaterial` before it, a solid fill under Reduce Transparency. Never draw a rim, sheen or material by hand in a screen.

```swift
CYGlassIconButton(systemImage: "square.and.arrow.up", label: "action.share", action: share)   // 44 pt round
CYGlassIconButton.close { dismiss() }
Menu { items } label: { CYGlassIconLabel(systemImage: "ellipsis") }
CYHeroBackButton()                                                    // glass back over a hero
statStrip.padding().cyGlass(in: Capsule())                            // any other glass chrome
```

### Floating page primary: `.cyFloatingPrimary`

The page's single primary button floats over the content with no bar, gradient or background behind it.

```swift
ScrollView { content }
    .cyFloatingPrimary { CYButton("立即报名", action: join) }
```

### Card: `CYCard` / `.cyCard()`

```swift
CYCard { VStack(alignment: .leading) { title; detail } }
```

### Photo card: `CYPhotoCard`, `CYImageCard`, `CYProgressiveBlur`

Every photo card puts its text on a progressive blur: the photo gets blurrier and darker toward the bottom (reference `refs-1201/cardgrad.jpg`). It is layered blurs with gradient masks, implemented once in `CYProgressiveBlur`; never a plain black gradient or a masked fade.

```swift
CYPhotoCard(aspectRatio: 3 / 4) {
    coverImage.resizable().scaledToFill()
} caption: {
    Text(route.name).cyText(.cardTitle)
    Text(route.summary).cyText(.meta)
}

CYImageCard(verbatim: topic.name, fallback: "topic.untitled", meta: topic.meta, imageURL: topic.cover)   // same blur

hero.overlay { CYProgressiveBlur(start: 0.5) { hero } }               // a full-bleed entry photo with a big title
```

### Row: `CYRow` (= `CYListRow`)

```swift
CYRow("钱包", meta: "余额与优惠券", trailing: .valueChevron("¥128.50")) { CYRowIcon(systemImage: "creditcard") }
CYRow("退出登录", trailing: .none).danger()
```

### Section header: `CYSectionHeader`

Small grey caps, optional subtitle, one blue text-link action.

```swift
CYSectionHeader("附近路线", actionTitle: "action.seeAll", action: showAll)
```

### Chip and segmented: `CYChip`, `CYChipRow`, `CYSegmented`, `CYTabs`

A chip always carries an icon; selected = white / black.

```swift
CYChip("美食", systemImage: "fork.knife", isSelected: filter == .food) { filter = .food }
CYChipRow(allTitle: "全部", items: categories, selection: $categoryID, icon: { $0.symbol }) { $0.name }
CYSegmented([CYSegment(Mode.list, "列表"), CYSegment(Mode.map, "地图")], selection: $mode)
```

### Half-height sheet: `CYSheet` (MP `cy-sheet`)

The **native** sheet with `.presentationDetents`. On iOS 26 the system sheet is already floating, inset, transparent Liquid Glass and turns opaque at full height; before iOS 26 it is the system sheet on a material. `CYSheet` only lays out the content: centred title, body, buttons pinned at the bottom. **No ✕**: swipe down, tap outside, or a Cancel button. It hugs its content by default; pass detents when the content changes height.

```swift
.cySheet(isPresented: $confirming) {
    CYSheet("确认报名") {
        Text("报名后可在门票中查看。").cyText(.body)
    } footer: {
        VStack(spacing: CYDS.Space.x2) {
            CYButton("确认", action: join)
            CYButton("取消", variant: .secondary) { confirming = false }
        }
    }
}

CYSheet("筛选", detents: [.half, .full]) { FilterList() } footer: { CYButton("完成", action: apply) }
```

Inside `cyThemePlay` the same sheet takes the look, with no stroke: STARDUST is the system glass, PAPER aged paper (yellowed fibres, stains, deckle edges, a corner curl), SURVIVAL minimal brushed metal, CYBER cut panel with one neon bar.

### Full screen: `.cyFullScreen`

`fullScreenCover` with a glass ✕ at top left (play, camera, scan, settlement). `showsClose: false` where leaving must go through the flow's own exit.

```swift
.cyFullScreen(isPresented: $scanning) { PosterScanView() }
```

### Layered: sheet on sheet, `CYSheetStack`

Present another `.cySheet` from inside a sheet and the system recedes the parent. To drill down inside one sheet, use a `NavigationStack` in it:

```swift
.cySheet(isPresented: $preparing) {
    CYSheetStack {
        DepartureSetup()                                              // NavigationLink → teammates → invite
            .navigationTitle("出发前")
    }
}
```

### Action list: `.cyOptionDialog`, `CYOptionMenu` (MP `cy-option-sheet`)

The native `confirmationDialog` or `Menu`. Destructive items (删除 / 移出 / 退出 / 注销 / 撤回 / 拉黑 …) take `role: .destructive`. A decision that cannot be undone is a native `.alert`.

```swift
.cyOptionDialog("更多", isPresented: $showsMore, items: [
    CYOptionSheetItem(id: "share", title: "分享", systemImage: "square.and.arrow.up"),
    CYOptionSheetItem(id: "delete", title: "删除", systemImage: "trash", isDanger: true)
]) { id in handle(id) }

CYOptionMenu(items: items, onSelect: handle) { CYGlassIconLabel(systemImage: "ellipsis") }
```

`CYOptionSheet` (the list drawn inside a sheet) stays for its call sites; the lint lists them as `option sheet`.

### Card to detail: `cyZoomSource`, `cyZoomDestination`

`.navigationTransition(.zoom(sourceID:in:))`: the detail grows out of the card it was opened from (iOS 18+; plain push before and under Reduce Motion).

```swift
@Namespace private var zoom
NavigationLink(value: route) { RouteCard(route).cyZoomSource(route.id, in: zoom) }
    .navigationDestination(for: Route.self) { RouteDetail($0).cyZoomDestination($0.id, in: zoom) }
```

### Centred modal: `CYModalPanel`, `CYModal` (MP `cy-modal`)

At most 60 % of the screen height, buttons pinned. The modal keeps its ✕.

```swift
.cyModal(isPresented: showRules, onDismiss: { showRules = false }) {
    CYModalPanel("规则", onClose: { showRules = false }) {
        Text(rules).cyText(.body)
    } footer: {
        CYButton("知道了") { showRules = false }
    }
}
```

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

### Tab bar: `CYPlayerTabBar`, `CYCapsuleTabRow`

Player: two floating glass capsules. Left 首页 · 漫游 · 俱乐部; right the avatar. Tapping the avatar springs it open into 频道 · 发布 · 我的 and the left capsule shrinks to icons. Merchant: its five tabs in one light capsule. The system `TabView` stays underneath (state is kept); each tab root carries `.cyCapsuleTabRoot()` and the `TabView` carries the bar. Pushed pages hide it with `cyPushedChrome()` as before.

```swift
TabView(selection: $tab) { … each root: .cyCapsuleTabRoot() … }
    .modifier(CYPlayerTabBarHost(selection: $tab, avatarURL: url, avatarName: name) { close in ChannelScreen(onClose: close) })
```

频道 is not a tab. It opens the existing square / channel browser `SessionSquareBrowserView` (MP `pages/square/list`) as a full-screen cover with its own 关闭.

## 4. Page templates and pop-ups

MP sources are the paths named in DESIGN-SYSTEM.md §2b (repository `chengyinhub-xcx`).

| Template | MP source file | SwiftUI type | Example screens |
|---|---|---|---|
| L1 first-level page (tab root) | `pages/index`, `pages/template`, `pages/roam`, `pages/member`; custom `tabBar` | `.cyPageL1(tab)` + `.cyCapsuleTabRoot()` | `DiscoveryTemplateBrowserView`, `ClubHomeView`, `AccountView` |
| L2 second-level page (pushed) | `components/cy/cy-nav-bar` | `.cyPageL2("key")`, one `.cyFloatingPrimary { CYButton(…) }` | `ClubPostReferenceView`, `SessionNearbyTeamView` |
| L2 overlay (hero photo / map) | `cy-nav-bar` transparent variant | `.cyPageL2Overlay(heroScrolledAway:)` + `CYHeroBackButton` | `ClubHomeView` hero pages, `CityRoamRootView` |
| L3 full-screen flow / overlay | play, roam live, camera, finish pages | `.cyFullScreen(isPresented:)` (glass ✕), or `.cyPageL3(onClose:)` for a pushed flow | `RoamPosterScanView`, `CityClaimFlow` |
| Half-height sheet peek / half / full | `components/cy/cy-sheet` | `CYSheet` in the native `.sheet` | confirmations, filters, station half-sheet |
| Layered | `cy-sheet` on `cy-sheet` | nested `.cySheet`, `CYSheetStack` | 出发前 → 选队友 → 邀请 |
| Centred modal | `components/cy/cy-modal` | `CYModalPanel`, `CYModal` | rules, destructive confirm |
| Action list | `components/cy/cy-option-sheet` | `.cyOptionDialog`, `CYOptionMenu` (native) | `TicketWalletDetailView`, `RoamPOIActions` |
| Toast (+ undo) | `components/cy/cy-toast` | `CYToast` / `.cyToast` | every write result |
| Look pop-up (theme play) | `pages/play/look-tokens.wxss`, game-proto `.gm-pop` | `CYSheet` / `CYModalPanel` inside `.cyThemePlay(look)` (`CYPopSurface`) | in-play pop-ups |
| Tabs | `components/cy/cy-tabs` | `CYTabs`, `CYSegmented` | list filters |
| Tab bar | custom `tabBar` | `CYPlayerTabBar`, `CYCapsuleTabRow` | player and merchant roots |
| Empty | `components/cy/cy-empty` | `CYEmptyState` | every empty list |
| Tokens | `style/tokens.wxss`, `app.wxss` | `CYDS`, `CYTextStyle`, `Theme.Generated` | |

Page variants are states of a template: list, grouped detail, form (errors as red text under the field), map + bottom sheet, gallery / feed, empty (owner illustration), loading (skeleton with the loaded shape), error + retry, guest (login prompt on write).

Pop-up timings (`CYDS.Motion`, ms in / out): sheet peek 260 / 200, half 300 / 250, full 340 / 280; modal 220 / 140; toast 220 / 150. One pop-up moves at a time, no bounce. System sheets use the system presentation animation.

Section 6.10 references (map pins with photo bubbles, collapsible invite card, checklist with a progress ring, edge glow, glowing toast) are for the screen lanes where they fit; the existing `CYEdgeGlow` is the edge-glow piece.

## 5. Lint

```
python3 tools/check_design_lint.py                    # check
python3 tools/check_design_lint.py --report App/Roam  # your files, with line numbers
python3 tools/check_design_lint.py --update           # lower the baseline after a sweep
```

It fails on: raw hex colours, fixed font sizes and violet outside `App/DesignSystem` (no allowlist); and, against `tools/design_lint_baseline.json`, on new

- system button styles (`.borderedProminent` / `.bordered` / `.borderless`, `.buttonBorderShape`, `.controlSize`) and page-level `ButtonStyle`s,
- removed button sizes (`size: .m / .s / .md / .sm / .xs`, `.cy(kind, .m)`),
- raw materials in a screen (`.ultraThinMaterial` …; use `.cyGlass(in:)`),
- `CYFooterBar(` (use `.cyFloatingPrimary`),
- `CYOptionSheet(` (use `.cyOptionDialog` / `CYOptionMenu`),
- light backgrounds or a forced light scheme in player views.

The baseline lists the violations on the tree per file and may only go down; migration lanes bring their files to zero. `tools/check_design_consistency.py` keeps the other one-system rules (raw colours, raw radius, hand-made sheets and scrims).

## 6. Migration notes for screen lanes

- Until a screen is migrated, a system `.borderedProminent` button in the dark player shell draws a white label on the white accent. Replace it with `CYButton` / `.buttonStyle(.cy(.primary))` first.
- A `Toggle` takes the accent as its on-colour; on the player side give it `.tint(CYDS.Tone.success)` so the white knob stays visible.
- `CYSheet(onClose:)` still compiles but is ignored: put a Cancel button in the footer where a sheet cannot be swiped away.
- `CYSheetContainer` (older name) sits in the native sheet like `CYSheet` but still shows its ✕; move its call sites to `CYSheet`.
- Chips that had no icon got a placeholder from `CYChipIcons` (`GlobalSearchView`, `HomeFeedView`, slot chips): replace it with the mini-program filter's own icon.
- UI flows that tapped `rootTabBar.tab.player.2` (发布) or `.4` (我的) must first tap `rootTabBar.avatar`; `.0`, `.1`, `.3` are unchanged, and 频道 is `rootTabBar.channel`.
- `CYRadius.card` is still 12 for old call sites; the card surface itself is 16 (`CYDS.Radius.card`).
