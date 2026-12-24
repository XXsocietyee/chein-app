# Native behaviour, audit A: discover, messages, channel, sign-up

Read-only code audit. No app code, tests or project files changed.

- **Commit:** `origin/ui/batch-1222-b27` @ `356f2834ea3a555a927ef6168d81fb2393792f72` ("Batch 27: six compile errors in L03, L10, L15 and L17 …"). All file:line are for that commit. The one exception is sign-up, which is read on `ui/u3-checkout-look-1223` and marked **(u3)**.
- **Release facts:** `CheinData.samplesAllowed` is false and live providers are always registered (`App/QuestifyApp.swift:348`). Every row judges the live view only.
- **Not listed:** the rows of `handoff/review-1222/dead-ends-ui3-1224.md` (branch `review/dead-ends-ui3-1224`), and `U3ChannelInfo*` (ui-1, `ui/kit-28-1224`).
- **Counts:** **37 pages**, **21 faults** (15 S, 6 M), 16 "needs a real phone" items.
  - Faults by check (main check of each row): Back 3 · Sheets 9 · AX5 3 · VoiceOver 4 · Haptics 1 · Keyboard 1 (fault 9, also counted under Sheets) · Pull to refresh 1.
  - Pages with no fault: 12. Of these, 7 draw only an unavailable / not-found page in Release.

Paths are under `CheinUI/Sources/` unless they start with `App/`.

## Pages

| page id | live view (Release) | Back | Sheets | AX5 | VoiceOver | Haptics | Keyboard | Refresh |
|---|---|---|---|---|---|---|---|---|
| channel | `L01Frame/U3ChannelLivePage.swift:592` (`U3ChannelLiveRoot`, tab root) | none | FAIL 8 | FAIL 13, 14 | pass | pass | pass | pass |
| impact-month | `L01Frame/ImpactSafety.swift:436` + `L01Frame/L01ImpactMonthLive.swift:9` | FAIL 1 | none | FAIL 14 | pass | pass | none | FAIL 21 |
| impact-memory | `L01Frame/L01ImpactMemoryLive.swift:15` (no Release opener found) | FAIL 1 | none | pass | pass | pass | none | none |
| widgets-gallery | `L01Frame/U3WidgetsGallery.swift:19` (system push from 设置) | pass | pass | pass | pass | pass | none | none |
| home-feed | `L02Discover/HomeFeed.swift:10` (not reachable in Release) | pass | FAIL 12 | FAIL 15 | pass | pass | none | pass |
| topic-list | `L02Discover/TopicActivity.swift:10` | pass | none | FAIL 15 | pass | pass | none | pass |
| activity-list | `L02Discover/TopicActivity.swift:423` | pass | none | pass | pass | pass | pass | pass |
| merchant-intro | `L02Discover/Merchant.swift:58` › `G1CMerchantIntro.swift:16` (`release: true`) | pass | pass | FAIL 15 | pass | pass | none | none |
| search | `L02Discover/Search.swift:8` | pass | FAIL 4, 5 | pass | pass | pass | pass | FAIL 21 |
| search-results | `L02Discover/Search.swift:486` | pass | none | FAIL 13, 15 | pass | pass | pass | FAIL 21 |
| search-map | `L02Discover/MapCity.swift:70` › `L02SearchMapLive.swift:307` | pass | FAIL 4, 5, 6 | pass | pass | pass | pass | none |
| city-picker | `L02Discover/MapCity.swift:720` | pass | none | FAIL 15 | pass | pass | pass | none |
| square | `L02Discover/Square.swift:112` (not reachable in Release) | pass | FAIL 4, 5, 7 | see list | see list | pass | pass | FAIL 21 |
| my-likes | `L02Discover/SavedNotify.swift:11` | pass | FAIL 7 | FAIL 13 | FAIL 16 | pass | none | pass |
| notifications | `L02Discover/SavedNotify.swift:556` | pass (see list) | pass | pass | pass | pass | none | pass |
| notify-settings | `L02Discover/SavedNotify.swift:1189` | pass | none | pass | pass | pass | none | none |
| scan-entry | `L02Discover/Scan.swift:12` (camera: `App/NativeQRScanner.swift:9`) | pass | FAIL 4 | FAIL 15 | pass | pass | pass | none |
| im-list | `L06Messages/IMListView.swift:12` | pass (see list) | pass | pass | pass | pass | none | pass |
| im-chat | `L06Messages/ChatView.swift:35` via `ChatLive.swift:450` | FAIL 1 | FAIL 8, 9, 10 | pass | pass | pass | FAIL 9 | pass |
| im-new | `L06Messages/People.swift:200` | FAIL 1, 2 | none | pass | pass | pass | pass | FAIL 21 |
| im-requests | unavailable page `L06Messages/Catalog.swift:201` | pass | none | pass | pass | pass | none | none |
| friend-profile | not-found page `L06Messages/Catalog.swift:184` | pass | none | pass | pass | pass | none | none |
| blocked-users | `L06Messages/PeopleViews.swift:831` | FAIL 1, 2 | none | FAIL 14 | pass | pass | none | FAIL 21 |
| social-privacy | unavailable page `L06Messages/Catalog.swift:201` | pass | none | pass | pass | pass | none | none |
| channel-create | unavailable page `L06Messages/Catalog.swift:201` | pass | none | pass | pass | pass | none | none |
| channel-chat | `L06Messages/ChatView.swift:35` (room) via `ChatLive.swift:450` | FAIL 1 | FAIL 8, 9, 10 | FAIL 15 | pass | pass | FAIL 9 | pass |
| post-detail | `L06Messages/PostViews.swift:7` | FAIL 1, 2 | FAIL 10 | pass | FAIL 17, 18 | pass | pass | FAIL 21 |
| post-compose | `L06Messages/PostComposeSheet.swift:18` (sheet from `L01Frame/Shell.swift:90`; pushed from post-detail) | FAIL 3 | FAIL 5 | pass | pass | pass | pass | none |
| activity-detail | `L11Checkout/L11LiveDetail.swift:90` | pass | pass | FAIL 15 | pass | pass | none | FAIL 21 |
| official-detail | `L11Checkout/L11LiveDetail.swift:90` | pass | pass | FAIL 15 | pass | pass | none | FAIL 21 |
| checkout | unavailable page `L11Checkout/Catalog.swift:138` | pass | FAIL 11 | pass | pass | none | none | none |
| checkout-success | unavailable page `L11Checkout/Catalog.swift:138` | pass | FAIL 11 | pass | pass | none | none | none |
| participant-pick | unavailable page `L11Checkout/Catalog.swift:138` | pass | FAIL 11 | pass | pass | none | none | none |
| official-inbox | unavailable page `L11Checkout/L11OfficialOps.swift:82` | pass | none | pass | pass | none | none | none |
| official-mine | unavailable page `L11Checkout/L11OfficialOps.swift:82` | pass | none | pass | pass | none | none | none |
| official-organizer | unavailable page `L11Checkout/L11OfficialOps.swift:82` | pass | none | pass | pass | none | none | none |
| sign-up | `App/RegistrationSheetView.swift:29` (u3), pushed from `L11LiveDetail.swift:333` | pass | FAIL 4, 5, 8 | FAIL 14 | FAIL 19 | FAIL 20 | pass | FAIL 21 |

Haptics were checked by search: there is no raw `.sensoryFeedback` and no feedback generator in L01Frame, L02Discover or L11Checkout at this commit. In L06 there are hits only in `U3ChannelInfo*`, which are excluded. `cheinHaptic` respects 触感反馈 (`CheinDesign/CheinTokens.swift:490-506`). The only raw haptics found are in the sign-up files on (u3), listed as fault 20.

## Faults

| no. | page(s) | what the player meets | file:line | smallest right repair (kit already has it) | size |
|---|---|---|---|---|---|
| 1 | impact-month, impact-memory, and, when opened from a tab (频道 rows / ✎ / 黑名单, 帖文 feed), im-chat, channel-chat, im-new, blocked-users, post-detail | These pages slide in on the frame's hand-made stack, not a system push. They have no system back button, only a drawn chevron. The edge swipe is a custom drag. VoiceOver's two-finger back does nothing. | stack `L01Frame/Shell.swift:162-205`, drag `:219-243`, push `L01Frame/Session.swift:386-391`; drawn backs `L01Frame/ImpactSafety.swift:522`, `L01Frame/Session.swift:1416`, `L06Messages/ChatView.swift:180-195`, `PostViews.swift:162-165`, `Components.swift:94-96` | Show `session.stack` through `CheinLaneStack(path:)` (`CheinRoute/CheinLaneStack.swift:154`) as `navigationDestination` pages. They then get `cheinPushedPage = true` and stop drawing their own back, as widgets-gallery already does from 设置. | M |
| 2 | im-new, blocked-users, post-detail | A second hand-made edge drag (`L06EdgeBack`) moves the page and calls `session.back()`. It runs on top of the system or frame swipe and turns the frame's swipe off (`CheinInnerNavigation`). | `L06Messages/ChannelViews.swift:189-222`; applied `People.swift:284`, `PeopleViews.swift:881`, `PostViews.swift:85` | Drop `.l06EdgeBack()` on the three pages, or return `content` unchanged when `cheinPushedPage` is true. | S |
| 3 | post-compose (post-detail reply bar › 展开编辑, own post ⋯ › 编辑) | The editor is pushed here, not presented. Back or the edge swipe leaves at once, and the typed post is lost without the 保存草稿 / 不保存 question. | `L06Messages/PostViews.swift:520`, `:1411` › `Session.swift:156-165`; guard `PostComposeSheet.swift:96-151` works only as a sheet | Present post-compose as a sheet from L06, as the frame does (`L01Frame/Shell.swift:90`, `L01Frame/Session.swift:379-386`). | M |
| 4 | search, search-map (筛选), scan-entry (输入城瘾码), square (reply / edit), sign-up (新增参与人) | A swipe down on a sheet with typed text throws the text away without asking. The sign-up participant form also opens at half height. | `L02Discover/Chrome.swift:432-435` (`CheinSheetHost` without `isDirty`) used at `Search.swift:1321`, `Scan.swift:122`, `:722`, `Square.swift:1569`; sign-up `App/RegistrationSheetView.swift:2247-2256` (u3), guard only while saving `App/ParticipantFormView.swift:476` (u3) | Pass `isDirty:` to `CheinSheetHost` (it already wires `cheinDirtyGuard`, `CheinDesign/CheinPopupHost.swift:109`, `:134`). For sign-up, present with `cheinSheet(isPresented:kind: .tall, isDirty:)`, or add `detents: [.large]` plus a dirty guard. | S |
| 5 | search, search-map, square, post-compose, sign-up | A sheet opens on top of a sheet: 筛选 › 选择日期 wheels and 全部品类 (a choice list drawn as a custom sheet), square pop-ups hosted inside its sheet, post-compose 草稿箱, and the sign-up +86 country list inside the participant form. | `L02Discover/Search.swift:1351-1352`, `:1444-1483`; `Square.swift:1069-1082`; `L06Messages/PostComposeSheet.swift:261-263`, `:371-374`; `App/PhoneCountryField.swift:84-100` (u3) inside `App/ParticipantFormView.swift:320` (u3) | Date: a `DatePicker(.compact)` row. 品类 and the country code: a `Picker(.menu)` / `Menu`. 草稿箱 and the country list: push inside the sheet's own `NavigationStack` (`navigationDestination`). Square: close the sheet, then present. | M |
| 6 | search-map | The map stacks sheets: the list sheet, then a pin or address sheet on top, while the place sheet blocks the map behind it. | `L02Discover/L02SearchMapLive.swift:689-745`, `:840`, `:915-916` | One `@State var route: SheetRoute?`: dismiss, then present. Add `.presentationBackgroundInteraction(.enabled(upThrough: .medium))` on the pin sheet (rules §3.3, maps). | M |
| 7 | my-likes, square | 分享 opens a sheet with one tile, 分享到…, which opens the system share sheet on top: two sheets for one share. | `L02Discover/SavedNotify.swift:120-127`, `:288`, `:301`, `:358` › `Chrome.swift:376-390` › `CheinDesign/CheinShareTargets.swift:66`; `Square.swift:1053` | Make 分享 a `ShareLink` with the item `CheinShareTargets` already builds. | S |
| 8 | channel, im-chat, channel-chat, sign-up | Choices and confirms are drawn by hand: the channel server ⋯ / 消息 ⋯ / room long-press menu, the chat message long-press menu (复制 / 举报), and the four sign-up confirms (本单不可退, 确认报名, 退出候补, 支付结果待确认) shown as floating cards. | `L01Frame/L01Channel.swift:1618-1760` (shown `U3ChannelLivePage.swift:73-77`); `L06Messages/ChatView.swift:1128-1250`; `App/RegistrationSheetView.swift:521-583`, `:259` (u3) | Channel: `Menu` / `.contextMenu`, or `session.menu` (system action sheet, as the message-row hold does, `U3ChannelLivePage.swift:445`). Chat: `.contextMenu` with `liveLiftItems` (`ChatLive.swift:168-189`). Sign-up: the system-alert wrapper `cyDialogSheet` (`App/DesignSystem/CYDSDialogSheet.swift:101`, u3). | M |
| 9 | im-chat, channel-chat | 查找聊天记录, 路线 and 表情 open a hand-drawn bottom panel. It has no detents and drags only by its header. It ignores the keyboard safe area, so its search field can sit under the keyboard. | `L06Messages/ChatView.swift:1400-1406` › `Components.swift:198-308` (`.ignoresSafeArea` `:265`); opened `ChatLive.swift:102`, `:129`, `:155`, `ChatView.swift:1637` | `.sheet(item:)` + `.cheinPresentation(.medium)` around the same content, as `L06DragSheet` (`ChannelViews.swift:67-92`) and the poll form (`ChatLive.swift:31`) do. | M |
| 10 | im-chat, channel-chat, post-detail | Tapping a picture opens a viewer drawn inside the page. The bar and back stay above it, and its full-width horizontal paging or drag starts at the left edge. | `L06Messages/ChatView.swift:1376-1389` › `ChatParts.swift:356-414`; `PostViews.swift:89-92` › `PostKit.swift:280-420` (`DragGesture` `:373-410`) | `.fullScreenCover(item:)` with the existing `CheinGlassClose`. | S |
| 11 | checkout, checkout-success, participant-pick | 查看我的订单 opens a sheet whose only way out is a loose back chevron. There is no Close. | `L11Checkout/Catalog.swift:185-187` › `CheinApp/CheinAppRoot.swift:427-436` (`CheinBackButton { dismiss() }`) | `.cheinSheetBar(title, close:)` (system Close at `.cancellationAction`, `CheinDesign/CheinPresentation.swift:91`), or push the orders page instead. | S |
| 12 | home-feed (not reachable) | 切换城市 on an empty live rail opens a custom city chooser sheet. | `L02Discover/HomeFeed.swift:569`, `:78-80` › `L02MCKit.swift:646-668` | Push the existing `city-picker`. | S |
| 13 | channel, search-results, my-likes | At AX5 a fixed-height box clips its text: the club banner (name, member line), the club result card, and the saved-theme card. | `L01Frame/L01ChannelParts.swift:192-193`; `L02Discover/Search.swift:976`; `SavedNotify.swift:354` | Keep `minHeight`, drop the fixed or `maxHeight`; clip only the picture layer (`L01ChannelParts.swift:177`). | S |
| 14 | channel, impact-month, blocked-users, sign-up | At AX5 rows stay side by side and squeeze the text: 邀请 / 活动 / 俱乐部 tiles, the 路线 / 地点 / 邮票 stats and the chart date line, the blocked row (avatar, name, 移出), and the sign-up 姓名 / 手机号 rows (the field is squeezed out). | `L01Frame/U3ChannelLivePage.swift:252-256`; `G1BImpactKit.swift:219`, `:280-286`; `L06Messages/PeopleViews.swift:909-928`; `App/RegistrationSheetView.swift:980-1015` (u3) | `AnyLayout(VStackLayout)` when `dynamicTypeSize.isAccessibilitySize`, as `L01ChannelParts.swift:342-344` and `IMListRow.swift:174-177` already do. | S |
| 15 | topic-list, search-results, city-picker, merchant-intro, scan-entry, channel-chat, activity-detail, official-detail, home-feed | At large sizes `lineLimit` cuts names and labels with "…": theme titles, result names, city names in the 3-column grid and the list, FAQ questions, 相册 / 输入编号, the group name in a room chat, and the event hero's 状态 · 分类 line. | `L02Discover/TopicActivity.swift:311`, `:315`; `Search.swift:1027`, `:1032`; `MapCity.swift:950`, `:959-960`, `:1024`; `G1CMerchantIntro.swift:757`, `:762`; `Scan.swift:281`, `:291-292`; `HomeFeed.swift:601`, `:605`; `L06Messages/ChatLive.swift:87-91`; `L11Checkout/Chrome.swift:1001-1012` | `.lineLimit(isAccessibilitySize ? nil : n)`. Use one column for the city grid at AX sizes (as `HomeFeed.swift:66`). Use `ViewThatFits` for the hero line (as `L11LiveDetail.swift:547-550`). | S |
| 16 | my-likes | A saved post card opens only through `.onTapGesture`. VoiceOver reads it as several stops with no button. The theme picture is a tap-gesture image. | `L02Discover/SavedNotify.swift:244-252`, `:299`, `:305-306`, `:328-330` | Make the card a `Button`, or use `.accessibilityElement(children: .combine)` + `.isButton` with ⋯ / 分享 as `accessibilityAction`s. | S |
| 17 | post-detail | VoiceOver reads the like button only as 赞. It does not say whether the player liked the post, and it does not read the count. | `L06Messages/PostViews.swift:655-661` | `.accessibilityValue(count)` + `.accessibilityAddTraits(liked ? .isSelected : [])`. | S |
| 18 | post-detail | A reply's menu (复制 / 举报 / 删除) opens only by long-press. VoiceOver has no action for it. | `L06Messages/PostViews.swift:457`, `:575-589`; `ChannelViews.swift:225-240` | `.accessibilityAction(named: 更多操作)`, as `ChatParts.swift:583` does. | S |
| 19 | sign-up | VoiceOver reads the ⊗ inside the phone field as 关闭 / Close, but it clears the number. | `App/PhoneCountryField.swift:141-150` (u3) | Label it with a clear-text key (清除 / Clear). | S |
| 20 | sign-up | Paid, cancelled, participant pick and saved haptics play even with 触感反馈 off. | `App/RegistrationAppPayRows.swift:66-67`, `App/RegistrationAlipayPayRows.swift:92-93`, `App/RegistrationStripePaySection.swift:92`, `App/ParticipantFormView.swift:477`, `L11Checkout/LiveParticipantPick.swift:153` (all u3) | App files: `cyHaptic(…)` (`App/DesignSystem/CYMotion.swift:60-66`, through `HapticsService`). CheinUI: `.cheinHaptic(.selection, trigger:)`. | S |
| 21 | impact-month, search, search-results, square, im-new, blocked-users, post-detail, activity-detail, official-detail, sign-up | The page reads from the server, but pulling down does nothing. The only re-read is a 重试 row after a failure, or none at all. | `L01Frame/ImpactSafety.swift:518`; `L02Discover/Search.swift:63-87`, `:558-571`; `Square.swift:472-482`; `L06Messages/People.swift:241-289`; `PeopleViews.swift:845-883`; `PostViews.swift:198-208`; `L11Checkout/L11LiveDetail.swift:116-130`; `L11Checkout/LiveCheckoutKit.swift:775-785` (u3) | `.refreshable { await load…() }` with the page's existing live read. Each of these keeps the shown content while it loads: impact `:462`, L11 `:155-173`, L06 `loadLive`. For search results, make the live `runSearch` awaitable. | S |

## Needs a real phone

1. notifications: each row has a rightward drag (reveal 已读) across the full width (`L02Discover/L02SNKit.swift:560`, `:648-675`). Does the system edge pan always win when a swipe starts on a row? If not, ignore drags with `startLocation.x < CheinSpace.side`.
2. im-list (pushed 消息请求 list): every live row keeps `cheinRowSwipe`, a UIKit pan that starts after 10 pt (`L06Messages/IMListRow.swift:62`, `CheinDesign/CheinComponents.swift:536-566`), though live rows have no actions (`IMListView.swift:448-452`). Does it ever take the back swipe?
3. Fault 2 under a system push: does a left-edge swipe pop once or twice?
4. Fault 9: with few messages, is the chat panel's search field under the keyboard?
5. Fault 3: post-compose pushed builds a second `NavigationStack` inside the push (`PostComposeSheet.swift:90`, `:147`). Do two bars show?
6. Chat composer in a direct chat at AX5: ＋ / ☺ / send glyphs in fixed 44 pt circles, which only rooms clamp (`ChatView.swift:1532-1534`, `:1595-1645`). Do they overflow?
7. Chat in the frame stack: does the composer rise with the keyboard with no gap (`L01Frame/Shell.swift:67-70`)?
8. impact-month hero number: `.lineLimit(1)` + `.minimumScaleFactor(0.5)` (`L01Frame/L01ImpactMonthLive.swift:87-96`). Is it cut at AX5?
9. channel search field: the label sits on the whole HStack (`L01Frame/L01Channel.swift:1338`). Does the clear button still read 清除 / Clear?
10. impact-memory: no Release opener was found (`L01Frame/ImpactSafety.swift:615`, `:639`, `:768` are sample bodies). Is it reachable at all?
11. search 筛选 price fields: `.numberPad` with no done key (`L02Discover/Search.swift:1617`). Does dragging the tall sheet dismiss the keyboard?
12. scan-entry, English, AX5: does the hint stay inside the fixed-height viewfinder (`L02Discover/Scan.swift:196`, `:469`)?
13. square: AX5 and VoiceOver not fully read. The page is not reachable in Release.
14. activity-detail ticket rows and sign-up ticket sheet rows at AX5: name and price in one HStack (`CheinDesign/CheinPaper.swift:569-588`, `L11Checkout/LiveCheckoutKit.swift:518-538` u3). Does the price wrap mid-number? Also the English pay button "Pay ¥… with WeChat Pay" in two lines with `minimumScaleFactor(0.8)`.
15. sign-up while typing: with the pinned dock above the keyboard (`LiveCheckoutKit.swift:786-790` u3), is the focused 姓名 / 手机号 field still visible?
16. sign-up is a pushed page. Back with a typed name or phone drops the draft without asking. `cyGuardedBack(when:onBack:)` exists (`App/DesignSystem/CYScreenStyle.swift:140`, u3). Owner decision: should a pushed form ask?
