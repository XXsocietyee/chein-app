# Native behaviour, audit A: discover, messages, channel, sign-up

Read at `origin/ui/batch-1222-b27` @ `356f2834ea3a555a927ef6168d81fb2393792f72`.

Work in progress. Modules are added one at a time.

## Interim: module A (L01Frame)
## 1. Pages

| page id | live view | Back | Sheets | AX5 | VoiceOver | Haptics | Keyboard | Refresh |
|---|---|---|---|---|---|---|---|---|
| channel | `L01Frame/U3ChannelLivePage.swift:592` (`U3ChannelLiveRoot`) > `:8` | none | FAIL A2 | FAIL A3, FAIL A4 | pass | pass | pass | pass |
| impact-month | `L01Frame/ImpactSafety.swift:436` (+ `L01ImpactMonthLive.swift:9`) | FAIL A1 | none | FAIL A5 | pass | pass | none | FAIL A6 |
| impact-memory | `L01Frame/L01ImpactMemoryLive.swift:15` | FAIL A1 | none | pass | FAIL A7 | pass | none | none |
| widgets-gallery | `L01Frame/U3WidgetsGallery.swift:19` | pass | pass | pass | pass | pass | none | none |

What each cell is based on:
- **Haptics**: every live view is in CheinUI and uses `cheinHaptic` (`CheinDesign/CheinTokens.swift:490`). None of them is in App/.
- **channel, Keyboard**: `L01ChanSearch` (`L01Channel.swift:1316-1320`) has `.submitLabel(.search)`. Both scroll views have `.scrollDismissesKeyboard(.immediately)` (`U3ChannelLivePage.swift:283`, `:407`). Nothing pins the field under the keyboard.
- **channel, Refresh**: there is `.refreshable { await pull() }` at `:284` and `:408`. It runs `store.load()`, the real read (`U3ChannelLiveData.swift:274`), and keeps the lists while loading (they are cleared only on an account change, `:257-270`).
- **channel, VoiceOver**:
  - Rail buttons are labelled and carry `.isSelected` (`L01Channel.swift:1111-1112`).
  - The banner name and ⋯ have labels (`L01ChannelParts.swift:191-196`, `L01Channel.swift:1362`).
  - Room rows have combine, `.isButton` and actions (`U3ChannelLivePage.swift:303-308`, `L01Channel.swift:1570-1571`).
  - Message rows have combine, `.isButton` and the swipe acts as actions (`L01Channel.swift:1841-1848`).
  - The category head gives its value (`L01ChannelParts.swift:257-259`).
  - The lift layer is `.isModal` with escape (`L01Channel.swift:1683-1685`).
- **channel, Sheets (the parts that pass)**: the invite uses the kit `cheinShareSheet` / `CheinShareSheet` (`U3ChannelLivePage.swift:85`, `:563`). The row hold menu is a system action sheet (`:445` `session.menu`, then `Shell.swift:1258` `cheinActions`). Delete is a system alert (`:493`, then `Shell.swift:1246`).
- **impact-month, VoiceOver**:
  - The hero is one element with a label (`L01ImpactMonthLive.swift:102-106`), and so is the chart (`G1BImpactKit.swift:296-297`).
  - Stats are combined (`:247`), and rows are combined inside a Button (`:131-136`, `:182`).
  - The back button and the share icon are labelled (`CheinDesign/CheinComponents.swift:168`, `Session.swift:976`). Decorative tiles are hidden (`G1BImpactKit.swift:203`).
- **impact-month, Sheets**: the share card and the 分享足迹卡 CTA are drawn only when `live == nil` (`ImpactSafety.swift:525`, `:566`), which is a known dead end.
- **widgets-gallery, Back**: this is a system push inside the 设置 stack. `CheinNavigationRoot` adds no stack inside a host (`CheinRoute/CheinLaneStack.swift:193-196`). The page's own `CheinBackButton` is drawn only when `!pushed` (`U3WidgetsGallery.swift:60`). The hosted shell turns off the edge swipe (`Shell.swift:155`).
- **widgets-gallery, Sheets**: 添加小组件 is a system `.sheet` (`CheinRoute/U3WidgetHowto.swift:22`). It has `.cancellationAction` ✕ with the label 关闭/Close (`:86-92`), a measured `.height` plus `.large` (`:48-51`, `:96`), and a visible drag indicator (`:97`). It has no input.
- **widgets-gallery, AX5**: the page titles and widget names scale (`U3WidgetsGallery.swift:105`, `:179-183`). The how-to rows switch to a VStack (`U3WidgetHowto.swift:136-138`). The widget faces are capped at `...xLarge` (`U3WidgetsGallery.swift:177`, `:756`) because they stand for fixed-size widgets, and VoiceOver reads their full text (`:186-188`, `:780-782`).
- **widgets-gallery, Refresh**: the values are a local App Group read (`App/CheinDataL01FrameLive.swift:622-644`), so nothing loads from the server.

## 2. Faults

| no. | page(s) | what the player meets | file:line | smallest right repair (kit) | size |
|---|---|---|---|---|---|
| A1 | impact-month, impact-memory (and every page the app's frame pushes) | The page slides in on a hand-made stack. It has no system navigation bar, a drawn `chevron.left` back button, a custom edge-drag instead of the system swipe, and no VoiceOver two-finger back (escape). | stack: `L01Frame/Shell.swift:162-205`; drag: `:219-243`; drawn back: `L01Frame/ImpactSafety.swift:522`, `L01Frame/Session.swift:1416` (used by `L01ImpactMemoryLive.swift:32`); push: `Session.swift:386-391` | Show the frame's `session.stack` through `CheinLaneStack(path:)` (`CheinRoute/CheinLaneStack.swift:154`) as `navigationDestination` pages. That is the same system push widgets-gallery already gets from 设置. Then set `\.cheinSystemBack` on those pages so `CheinBackButton` steps aside (`CheinComponents.swift:150`). | M |
| A2 | channel | The server ⋯ menu, the 消息 ⋯ menu and the long-press on a club room open a hand-drawn floating menu with a blurred backdrop instead of a system menu. | layer: `L01Frame/L01Channel.swift:1618-1760`; shown at `L01Frame/U3ChannelLivePage.swift:73-77`; opened at `:245`, `:297-300`, `:365-367` (and `:201` for a game server) | Wrap the ⋯ buttons in a SwiftUI `Menu` and give the room row `.contextMenu` with the same `L01ChanLiftItem`s. Or send all three through `session.menu`, which shows them as the system action sheet (`cheinActions`) exactly as the message-row hold already does (`U3ChannelLivePage.swift:445`). | S |
| A3 | channel | At the largest text sizes the club banner stays 128 pt tall and is clipped, so a long club name and the member line are cut off. | `L01Frame/L01ChannelParts.swift:192-193` (`.frame(height: L01ChanMetric.banner)` + `.clipped()`) | Use `.frame(minHeight: L01ChanMetric.banner)` and clip only the picture layer (`:177`), not the text. | S |
| A4 | channel | At accessibility sizes the three tiles 邀请 / 活动 / 俱乐部 stay side by side in the narrow panel, so their labels break inside a word. | `L01Frame/U3ChannelLivePage.swift:252-256` | Switch to `AnyLayout(VStackLayout)` when `dynamicTypeSize.isAccessibilitySize`, as `L01ChanMessagesHead` does (`L01ChannelParts.swift:342-344`). | S |
| A5 | impact-month | At accessibility sizes the three stats (路线 / 地点 / 邮票) and the chart's date line (start / 今天 / end) stay in one row, so the labels break mid-word. | `L01Frame/G1BImpactKit.swift:219` (`G1BStats`), `:280-286` (date row); used at `L01ImpactMonthLive.swift:22-35` | Switch to a VStack at `isAccessibilitySize`, as `G1BRow` already reads `typeSize` (`G1BImpactKit.swift:130`, `:159`, `:169`). | S |
| A6 | impact-month | The page reads the month from the server, but pulling down does nothing. The only way to read again is the 重试 button after a failure. | `L01Frame/ImpactSafety.swift:518` (`L01Scroll`, no `.refreshable`); read at `:452-465` | Add `.refreshable { await load() }` on the `L01Scroll`. `load()` keeps the loaded month while it reads, because `.loading` is set only when `live == nil` (`:462`). | S |
| A7 | impact-memory | VoiceOver's headings rotor does not find the page title 老城记忆. Only the empty line under it is a heading. | `L01Frame/Session.swift:1419-1421` (`L01PushedHeader` title has no `.isHeader`); page `L01ImpactMemoryLive.swift:32` | Add `.accessibilityAddTraits(.isHeader)` to the title in `L01PushedHeader`, as impact-month's own title has (`ImpactSafety.swift:537`). | S |

## 3. Needs a real phone

- impact-month hero (`L01Frame/L01ImpactMonthLive.swift:87-96`): `.lineLimit(1)` + `.minimumScaleFactor(0.5)` on a 112 pt `@ScaledMetric` number next to 条路线. At AX5, check that the number is not cut with "…".
- channel search field (`L01Frame/L01Channel.swift:1338`): `.accessibilityLabel(placeholder)` sits on the whole HStack, not on the `TextField`. Check that the clear button still reads 清除 / Clear (`:1331`) and not the placeholder.
- channel lift menu at AX5 (`L01Frame/L01Channel.swift:1636-1660`): the position is computed from fixed 48 pt rows. Check that the menu stays on screen and that its rows are not cut. This matters only until A2 is fixed.
- impact-memory: I found no Release opener (see the top of this file). Confirm whether any link or deep link reaches it. If none does, the page is unreachable rather than faulty.

## Interim: module D (L11Checkout, sign-up)
## 1. Page table

| page id | live view | Back | Sheets | AX5 | VoiceOver | Haptics | Keyboard | Refresh |
|---|---|---|---|---|---|---|---|---|
| activity-detail | `CheinUI/Sources/L11Checkout/L11LiveDetail.swift:90` | pass | pass | FAIL D1 | pass | pass | none | FAIL D2 |
| official-detail | `CheinUI/Sources/L11Checkout/L11LiveDetail.swift:90` (+ App dock/recovery `App/CheinDataL11CheckoutLive.swift:576`, `:719`) | pass | pass | FAIL D1 | pass | pass | none | FAIL D2 |
| checkout | `CheinUI/Sources/L11Checkout/Catalog.swift:138` | pass | FAIL D3 | pass | pass | none | none | none |
| checkout-success | `CheinUI/Sources/L11Checkout/Catalog.swift:138` | pass | FAIL D3 | pass | pass | none | none | none |
| participant-pick | `CheinUI/Sources/L11Checkout/Catalog.swift:138` | pass | FAIL D3 | pass | pass | none | none | none |
| official-inbox | `CheinUI/Sources/L11Checkout/L11OfficialOps.swift:82` | pass | none | pass | pass | none | none | none |
| official-mine | `CheinUI/Sources/L11Checkout/L11OfficialOps.swift:82` | pass | none | pass | pass | none | none | none |
| official-organizer | `CheinUI/Sources/L11Checkout/L11OfficialOps.swift:82` | pass | none | pass | pass | none | none | none |
| sign-up | `App/RegistrationSheetView.swift:29 (ui/u3)` | pass | FAIL D4, D5, D6 | FAIL D7 | FAIL D8 | FAIL D9 | pass | FAIL D10 |

What the passes rest on:
- Back: `l11Nav` (`Chrome.swift:164-204`) draws its own chevron only when `!cheinPushedPage`, otherwise keeps the system back (`:198`); the hosted `CheinLaneStack` (`CheinLaneStack.swift:171-174`) keeps the outer push. `L11OpsNav` same rule (`L11OfficialOps.swift:57`, `:74`). Sign-up: system back + large title (`App/RegistrationSheetView.swift:222-225 (ui/u3)`); back hidden only on the confirmed result, which has 完成 at top trailing (`:225-232`); participant pick is a `navigationDestination` push (`:257`).
- Sheets (detail): ⋯ menu and report reasons are `cheinActions` = system `confirmationDialog` (`L11LiveShare.swift:83-84`, `CheinPresentation.swift:411-427`); share = kit `cheinShareSheet` (`L11LiveShare.swift:118`); meeting point = `cheinActions` (`L11LiveDetail.swift:128`); official sign-in = one system sheet (`App/CheinDataL11CheckoutLive.swift:601-605`).
- VoiceOver (detail): toolbar icons labelled zh/en (`L11LiveShare.swift:98`, `:100`, `Chrome.swift:383`); rows are Buttons or `.combine` (`CheinPaper.swift:625-631`); section titles and hero title `.isHeader` (`CheinPaper.swift:456`, `Chrome.swift:981`); stats combined (`CheinPaperKit.swift:388-389`); skeleton labelled (`Chrome.swift:553-555`); decorative icons hidden.
- Haptics (detail): only `cheinHaptic` (`Chrome.swift:384`, `:1165`; `App/CheinDataL11CheckoutLive.swift:593-594`, `:756`).
- Keyboard (sign-up): name `.textContentType(.name)` + `.submitLabel(.next)` → phone (`App/RegistrationSheetView.swift:991-995 (ui/u3)`); phone `.keyboardType(.phonePad)` + `.textContentType(.telephoneNumber)` (`App/PhoneCountryField.swift:133-134 (ui/u3)`); `.scrollDismissesKeyboard(.interactively)` (`App/RegistrationSheetView.swift:212 (ui/u3)`, `CheinUI/Sources/L11Checkout/LiveCheckoutKit.swift:784 (ui/u3)`); dock in `safeAreaInset(.bottom)` rides above the keyboard (`LiveCheckoutKit.swift:786-790 (ui/u3)`), inline in the scroll at AX sizes (`:778-780`). Promo code is a system alert field (`App/RegistrationSheetView.swift:238-245 (ui/u3)`). No ID-number field exists. Add-participant form: same name/phone setup (`App/ParticipantFormView.swift:301-305`, `:320-333`, `:371 (ui/u3)`).
- Sign-up bottom button at AX5: kit dock style takes two lines at AX sizes (`CheinPaper.swift:424-433`) and the dock moves inline (`LiveCheckoutKit.swift:778 (ui/u3)`); see "needs a real phone" for long English labels.

## 2. Faults

| no. | page(s) | what the player meets | file:line | smallest right repair (kit already has it) | size |
|---|---|---|---|---|---|
| D1 | activity-detail, official-detail | At AX5 the hero kicker (状态 · 分类 / 城瘾官方) stays on one line and is cut with "…". | `CheinUI/Sources/L11Checkout/Chrome.swift:1001-1012` (HStack, `.lineLimit(1)` at `:1011`); status word `CheinUI/Sources/CheinDesign/CheinPaper.swift:666` | Wrap the kicker in `ViewThatFits(in: .horizontal) { HStack … ; VStack(alignment: .leading) … }` as the official meta row already does (`L11LiveDetail.swift:547-550`), and drop `lineLimit(1)` at accessibility sizes. | S |
| D2 | activity-detail, official-detail | The event is read from the server, but pulling down does nothing; the only re-read is 重试 on the error state. | `CheinUI/Sources/L11Checkout/L11LiveDetail.swift:116-130` (no `.refreshable`; `L11Scroll` has none, `Chrome.swift:22-27`) | `.refreshable { await load() }` on the `L11Scroll` in `L11LiveDetailPage.body`; `load()` already keeps the shown content until the answer (`:155-173`). | S |
| D3 | checkout, checkout-success, participant-pick | 查看我的订单 opens a sheet whose only way out is a loose chevron-left drawn above the orders page; no Close at the leading toolbar spot. | `CheinUI/Sources/L11Checkout/Catalog.swift:185-187`; `CheinUI/Sources/CheinApp/CheinAppRoot.swift:427-436` (`CheinBackButton { dismiss() }`) | Give the sheet a `.cancellationAction` Close (`ToolbarItem(placement: .cancellationAction)`) inside the orders page's own bar instead of `CheinBackButton`, or push the orders page (`go`) instead of a sheet. | S |
| D4 | sign-up | 本单不可退, 确认报名, 退出候补 and 支付结果待确认 come up as custom floating cards over the page, not the system alert; the nav bar back stays live beside them. | `App/RegistrationSheetView.swift:521-583 (ui/u3)` (`cyRevolutConfirmModal` ×4 → `cyFloatingDialog` overlay, `App/DesignSystem/CYLiquidPopups.swift:146 (ui/u3)`), mounted with `.overlay { systemDialogs }` `:259` | Use the App's system-alert wrapper `cyDialogSheet` (`App/DesignSystem/CYDSDialogSheet.swift:101 (ui/u3)`, "The system `.alert`"), as `ParticipantFormView` does (`App/ParticipantFormView.swift:478`). | M |
| D5 | sign-up (新增参与人 / 查看参与人 sheet) | The add-participant form opens at half height (medium + large), and a swipe down throws away a typed name and phone without asking. | `App/RegistrationSheetView.swift:2247-2256 (ui/u3)` (`cyLayeredSheet` default detents `[.medium, .large]`, `App/DesignSystem/CYDSPopups.swift:1722 (ui/u3)`); guard only while saving `App/ParticipantFormView.swift:476 (ui/u3)` | Pass `detents: [.large]` to `cyLayeredSheet`, and `.interactiveDismissDisabled(model.busy || draftChanged)` + 放弃修改 / 继续编辑 confirmation (the `cheinDirtyGuard` pattern; or present it with `cheinSheet(isPresented:kind:.tall,isDirty:)`). | S |
| D6 | sign-up (add-participant sheet) | Tapping +86 in the add-participant sheet opens the country list as a second sheet on top of the first. | `App/PhoneCountryField.swift:84-100 (ui/u3)` used inside the sheet at `App/ParticipantFormView.swift:320 (ui/u3)` | Inside a sheet, push the country list (`navigationDestination(isPresented:)`, the form already sits in a `NavigationStack`, `App/RegistrationSheetView.swift:2249 (ui/u3)`) or use a `Menu`/`Picker` for the two codes. | S |
| D7 | sign-up | At AX5 the 手机号 row puts the label, the +86 button (fixed size) and the number field in one row; the number field is squeezed to almost nothing. Same for 姓名 + field. | `App/RegistrationSheetView.swift:1002-1015 (ui/u3)` (HStack, label `minWidth: 64` `:1009`), name row `:980-998`; country button `.fixedSize()` `App/PhoneCountryField.swift:185 (ui/u3)` | Switch to a VStack (label above field) when `dynamicTypeSize.isAccessibilitySize` — the view already reads `dynamicTypeSize` (`App/RegistrationSheetView.swift:39 (ui/u3)`). | S |
| D8 | sign-up (phone field, page and add-participant sheet) | VoiceOver reads the ⊗ button inside the phone field as "关闭 / Close", but it clears the number. | `App/PhoneCountryField.swift:141-150 (ui/u3)` (`accessibilityLabel(Text("action.close"))`; string = 关闭/Close, `Resources/Localizable.xcstrings:6231`) | Label it with a clear-text key (清除 / Clear) from the string catalog. | S |
| D9 | sign-up (WeChat / Alipay / Stripe pay rows, participant choice, add-participant save) | Paid / cancelled / pick / saved buzz even when 设置 › 触感反馈 is off. | raw `.sensoryFeedback`: `App/RegistrationAppPayRows.swift:66-67 (ui/u3)`, `App/RegistrationAlipayPayRows.swift:92-93 (ui/u3)`, `App/RegistrationStripePaySection.swift:92 (ui/u3)`, `App/ParticipantFormView.swift:477 (ui/u3)`, `CheinUI/Sources/L11Checkout/LiveParticipantPick.swift:153 (ui/u3)` | App files: `cyHaptic(.success, trigger: stage, where: Self.becamePaid)` / `.warning … Self.becameCancelled` / `cyHaptic(.success, trigger: savedTick)` (`App/DesignSystem/CYMotion.swift:60-66 (ui/u3)`, routed through `HapticsService`); CheinUI file: `.cheinHaptic(.selection, trigger: picked)`. | S |
| D10 | sign-up | Price quote, participants and event info are server reads, but pulling the page down does nothing; only inline 重试 / 重新获取价格 rows re-read. | `CheinUI/Sources/L11Checkout/LiveCheckoutKit.swift:775-785 (ui/u3)` (ScrollView, no `.refreshable`); reads at `App/RegistrationSheetView.swift:2196-2207 (ui/u3)` | `.refreshable { await flow.loadParticipants(); await flow.requestQuote() }` on `RegistrationLiquidSections` (passes to the kit ScrollView through the environment); content stays while it runs. | S |

## 3. Needs a real phone

- activity-detail ⋯ › 举报活动: one `confirmationDialog` closes and a second opens on the same anchor (`L11LiveShare.swift:83-84`, `:163`). Does the reasons sheet reliably appear after the menu closes?
- activity-detail ticket rows and sign-up ticket sheet rows at AX5: name + price in one HStack with no AX switch (`CheinPaper.swift:569-588`, `L11LiveDetail.swift:443-452`; `LiveCheckoutKit.swift:518-538 (ui/u3)`). Does the price wrap mid-number?
- Sign-up bottom button in English at AX5: "Pay ¥12.50 with WeChat Pay" in 2 lines + `minimumScaleFactor(0.8)` (`Chrome.swift:1155-1157`, `CheinPaper.swift:430`). Cut or not?
- Sign-up while typing at default size: the pinned dock (pay method + consent + reason + button) above the keyboard — is the focused 姓名 / 手机号 field still visible (`LiveCheckoutKit.swift:786-790 (ui/u3)`)?
- Sign-up back with a typed name/phone pops and drops the draft with no question. It is a pushed page (no sheet rule applies), and the App has `cyGuardedBack(when:onBack:)` (`App/DesignSystem/CYScreenStyle.swift:140 (ui/u3)`) if a guard is wanted. Owner decision.
- Host avatar letter (`Chrome.swift:432-435`, scaled into a fixed 40 pt frame at `L11LiveDetail.swift:433-435`): does the AX5 letter spill out of the circle?
