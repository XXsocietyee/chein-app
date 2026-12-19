# NATIVE-POPUPS-1219 — every CheinUI pop-up on the CheinDesign kit (A–F)

Branch `qa/native-popups-1219` (from `origin/qa/round2-1219`). One commit per lane (L01–L20), plus a
leftovers commit for L01 / L07 / L08. Compiled only via `gh workflow run cheinui-compile.yml`, with no local builds or simulators.
Only presentation code was changed: content, copy, actions and accessibility labels are unchanged.

## Rule applied

| type | used for | kit |
|---|---|---|
| A | critical confirm / error (destructive red) | `CheinAlertHost` → system `UIAlertController(.alert)` |
| B | ≤ 6 actions | `CheinActionsHost` → system `UIAlertController(.actionSheet)` |
| C | pickers, share, small panels | `CheinSheetHost(kind: .medium)` (medium + large detents, grabber) |
| D | forms and long content | `CheinSheetHost(kind: .tall)` + kit header (large title left, `CheinFormConfirm`, round × top-right); unsaved input uses `cheinDirtyGuard` (放弃修改 / 保存草稿 / 继续编辑) |
| E | camera / scan, viewers, results | `.cheinCover` / existing `fullScreenCover` |
| F | push | unchanged |

## Kit addition (additive, CheinDesign otherwise frozen)

`CheinUI/Sources/CheinDesign/CheinPopupHost.swift`: `CheinAlertHost`, `CheinActionsHost` and `CheinSheetHost`.
They let lane code that shows a pop-up by mounting a view (`if let x { Host(...) }`) present the system pop-up
instead. The A and B hosts present from the topmost view controller, so they work over a sheet. They wait for a
closing sheet to finish first. Unmounting a host dismisses it without calling `onClose`. Action taps call only
the action, so callers clear their own state inside it.

Stacked sheets (a sheet opened from a sheet) are nested: each level presents the next one from inside its
content. This is done with recursive `…Level(depth:)` / `…Stack` views over the lane's existing pile or `covered`
array, so the lane state model is unchanged. All lane-drawn scrims, drag engines, grabber gestures, pop
springs, and the sheet-height/drag preference keys that only fed them were removed.

## Inventory (every kit site in CheinUI/Sources, excluding the kit itself)

`before` is the lane's hand-drawn overlay (a scrim plus a card, menu or drag panel) unless the row says otherwise.
Shared lane hosts (`…SheetHost`, `…Stage`, `…Deck`, `…Dialog…`) serve every page of the lane. For those, the
prototype id column names the lane.

| file:line | screen | before → after | prototype id |
|---|---|---|---|
| `L01Frame/L01Home.swift:41` | L01Frame · HomePage | lane overlay (scrim + drawn card/panel) → D tall sheet | L01 shared chrome (all lane pages) |
| `L01Frame/L01Me.swift:133` | L01Frame · MeRoot | lane overlay (scrim + drawn card/panel) → D tall sheet | L01 shared chrome (all lane pages) |
| `L01Frame/L01Roam.swift:214` | L01Frame · RoamPage | lane overlay (scrim + drawn card/panel) → D tall sheet | L01 shared chrome (all lane pages) |
| `L01Frame/RootMine.swift:156` | L01Frame · L01DeckHost | lane overlay (scrim + drawn card/panel) → B action sheet | L01 shared chrome (all lane pages) |
| `L01Frame/RootMine.swift:171` | L01Frame · L01DeckHost | lane overlay (scrim + drawn card/panel) → A alert | L01 shared chrome (all lane pages) |
| `L01Frame/RootMine.swift:197` | L01Frame · L01DeckLevel | lane overlay (scrim + drawn card/panel) → C/D sheet (by item) | L01 shared chrome (all lane pages) |
| `L01Frame/Shell.swift:1172` | L01Frame · L01Popups | lane overlay (scrim + drawn card/panel) → A alert | L01 shared chrome (all lane pages) |
| `L01Frame/Shell.swift:1183` | L01Frame · L01Popups | lane overlay (scrim + drawn card/panel) → B action sheet | L01 shared chrome (all lane pages) |
| `L02Discover/Chrome.swift:398` | L02Discover · L02SharePanel | lane overlay (scrim + drawn card/panel) → C medium sheet | L02 shared chrome (all lane pages) |
| `L02Discover/Chrome.swift:445` | L02Discover · L02Cover | lane overlay (scrim + drawn card/panel) → D tall sheet | L02 shared chrome (all lane pages) |
| `L02Discover/Chrome.swift:461` | L02Discover · L02ConfirmCard | lane overlay (scrim + drawn card/panel) → A alert | L02 shared chrome (all lane pages) |
| `L02Discover/Chrome.swift:525` | L02Discover · L02Menu | lane overlay (scrim + drawn card/panel) → B action sheet | L02 shared chrome (all lane pages) |
| `L02Discover/L02MCKit.swift:122` | L02Discover · L02MCSheet | lane overlay (scrim + drawn card/panel) → C/D sheet (by item) | L02 shared chrome (all lane pages) |
| `L02Discover/L02SNKit.swift:341` | L02Discover · L02SNActionSheet | lane overlay (scrim + drawn card/panel) → B action sheet | L02 shared chrome (all lane pages) |
| `L02Discover/L02SNKit.swift:370` | L02Discover · L02SNDialog | lane overlay (scrim + drawn card/panel) → A alert | L02 shared chrome (all lane pages) |
| `L02Discover/L02SRParts.swift:562` | L02Discover · L02SRSheet | lane overlay (scrim + drawn card/panel) → C medium sheet | L02 shared chrome (all lane pages) |
| `L02Discover/Scan.swift:53` | L02Discover · L02ScanEntry | lane overlay (scrim + drawn card/panel) → E full-screen cover | L02 shared chrome (all lane pages) |
| `L02Discover/Scan.swift:61` | L02Discover · L02ScanEntry | lane overlay (scrim + drawn card/panel) → D tall sheet | L02 shared chrome (all lane pages) |
| `L02Discover/Scan.swift:663` | L02Discover · L02SCSheet | lane overlay (scrim + drawn card/panel) → C medium sheet | L02 shared chrome (all lane pages) |
| `L02Discover/Scan.swift:686` | L02Discover · L02SCDialog | lane overlay (scrim + drawn card/panel) → A alert | L02 shared chrome (all lane pages) |
| `L02Discover/Square.swift:1528` | L02Discover · L02SQSheet | lane overlay (scrim + drawn card/panel) → E full-screen cover | L02 shared chrome (all lane pages) |
| `L02Discover/Square.swift:1535` | L02Discover · L02SQSheet | lane overlay (scrim + drawn card/panel) → C/D sheet (by item) | L02 shared chrome (all lane pages) |
| `L03RoamLive/L03Chrome.swift:293` | L03RoamLive · L03Popups | lane overlay (scrim + drawn card/panel) → A alert | L03 shared chrome (all lane pages) |
| `L03RoamLive/L03Chrome.swift:305` | L03RoamLive · L03Popups | lane overlay (scrim + drawn card/panel) → B action sheet | L03 shared chrome (all lane pages) |
| `L03RoamLive/L03Map.swift:892` | L03RoamLive · L03PopMenuBox | lane overlay (scrim + drawn card/panel) → B action sheet | L03 shared chrome (all lane pages) |
| `L03RoamLive/L03Map.swift:921` | L03RoamLive · L03ConfirmBox | lane overlay (scrim + drawn card/panel) → A alert | L03 shared chrome (all lane pages) |
| `L04Passport/L04Chrome.swift:682` | L04Passport · L04Confirm | lane overlay (scrim + drawn card/panel) → A alert | L04 shared chrome (all lane pages) |
| `L04Passport/ToolsPages.swift:1949` | L04Passport · L04MotionSheet | lane overlay (scrim + drawn card/panel) → C medium sheet | L04 shared chrome (all lane pages) |
| `L05Journey/AlbumObjects.swift:599` | L05Journey · ObjectSheetStack | lane overlay (scrim + drawn card/panel) → D tall sheet | L05 shared chrome (all lane pages) |
| `L05Journey/AlbumObjects.swift:608` | L05Journey · ObjectSheetStack | lane overlay (scrim + drawn card/panel) → D tall sheet | L05 shared chrome (all lane pages) |
| `L05Journey/Chrome.swift:668` | L05Journey · L05DragSheet | lane overlay (scrim + drawn card/panel) → C/D sheet (by item) | L05 shared chrome (all lane pages) |
| `L05Journey/Collection.swift:14` | L05Journey · L05SheetHost | lane overlay (scrim + drawn card/panel) → C/D sheet (by item) | L05 shared chrome (all lane pages) |
| `L05Journey/Collection.swift:29` | L05Journey · L05PopAsk | lane overlay (scrim + drawn card/panel) → A alert | L05 shared chrome (all lane pages) |
| `L05Journey/JourneySettle.swift:768` | L05Journey · L05RptThanks | lane overlay (scrim + drawn card/panel) → C medium sheet | L05 shared chrome (all lane pages) |
| `L06Messages/ChannelAdmin.swift:91` | L06Messages · L06ChannelPromptLayer | lane overlay (scrim + drawn card/panel) → B action sheet | L06 shared chrome (all lane pages) |
| `L06Messages/ChannelAdmin.swift:93` | L06Messages · L06ChannelPromptLayer | lane overlay (scrim + drawn card/panel) → A alert | L06 shared chrome (all lane pages) |
| `L06Messages/ChannelViews.swift:111` | L06Messages · L06Popups | lane overlay (scrim + drawn card/panel) → B action sheet | L06 shared chrome (all lane pages) |
| `L06Messages/ChannelViews.swift:124` | L06Messages · L06Popups | lane overlay (scrim + drawn card/panel) → A alert | L06 shared chrome (all lane pages) |
| `L06Messages/PeopleKit.swift:415` | L06Messages · L06PeoplePopups | lane overlay (scrim + drawn card/panel) → B action sheet | L06 shared chrome (all lane pages) |
| `L06Messages/PeopleKit.swift:429` | L06Messages · L06PeoplePopups | lane overlay (scrim + drawn card/panel) → A alert | L06 shared chrome (all lane pages) |
| `L07Discord/Channels.swift:332` | L07Discord · DiscordChannelSettingsPage | lane overlay (scrim + drawn card/panel) → A alert | L07 shared chrome (all lane pages) |
| `L07Discord/Channels.swift:562` | L07Discord · DiscordPopConfirm | lane overlay (scrim + drawn card/panel) → A alert | L07 shared chrome (all lane pages) |
| `L07Discord/Chrome.swift:1026` | L07Discord · DiscordDialogCard | lane overlay (scrim + drawn card/panel) → A alert | L07 shared chrome (all lane pages) |
| `L07Discord/Events.swift:331` | L07Discord · DiscordDecisionOverlay | lane overlay (scrim + drawn card/panel) → B action sheet | L07 shared chrome (all lane pages) |
| `L07Discord/Events.swift:340` | L07Discord · DiscordDecisionOverlay | lane overlay (scrim + drawn card/panel) → B action sheet | L07 shared chrome (all lane pages) |
| `L08Clubs/Chrome.swift:506` | L08Clubs · L08Banners.preview | lane overlay (scrim + drawn card/panel) → C medium sheet | L08 shared chrome (all lane pages) |
| `L08Clubs/ClubForms.swift:940` | L08Clubs · L08Alert | lane overlay (scrim + drawn card/panel) → A alert | L08 shared chrome (all lane pages) |
| `L09ClubOffice/OfficeChrome.swift:968` | L09ClubOffice · OfficeAlertModifier | lane overlay (scrim + drawn card/panel) → A alert | L09 shared chrome (all lane pages) |
| `L09ClubOffice/OfficeChrome.swift:985` | L09ClubOffice · OfficeActionsModifier | lane overlay (scrim + drawn card/panel) → B action sheet | L09 shared chrome (all lane pages) |
| `L10Teams/Support.swift:142` | L10Teams · L10SheetChrome | lane overlay (scrim + drawn card/panel) → C/D sheet (by item) | L10 shared chrome (all lane pages) |
| `L10Teams/Support.swift:1273` | L10Teams · L10Dialog | lane overlay (scrim + drawn card/panel) → A alert | L10 shared chrome (all lane pages) |
| `L10Teams/TopicDetailView.swift:1778` | L10Teams · TopicActionCard | lane overlay (scrim + drawn card/panel) → B action sheet | L10 shared chrome (all lane pages) |
| `L10Teams/TopicDetailView.swift:1946` | L10Teams · TopicDeck | lane overlay (scrim + drawn card/panel) → C/D sheet (by item) | L10 shared chrome (all lane pages) |
| `L10Teams/TopicStoryView.swift:818` | L10Teams · StoryActionCard | lane overlay (scrim + drawn card/panel) → B action sheet | L10 shared chrome (all lane pages) |
| `L11Checkout/CheckoutView.swift:1209` | L11Checkout · CheckoutView.noticeAlert | lane overlay (scrim + drawn card/panel) → A alert | L11 shared chrome (all lane pages) |
| `L11Checkout/CheckoutView.swift:1222` | L11Checkout · CheckoutView.noticeAlert | lane overlay (scrim + drawn card/panel) → A alert | L11 shared chrome (all lane pages) |
| `L11Checkout/Chrome.swift:167` | L11Checkout · L11SheetStage.level | lane overlay (scrim + drawn card/panel) → C medium sheet | L11 shared chrome (all lane pages) |
| `L11Checkout/Chrome.swift:171` | L11Checkout · L11SheetStage.level | lane overlay (scrim + drawn card/panel) → C medium sheet | L11 shared chrome (all lane pages) |
| `L11Checkout/Chrome.swift:671` | L11Checkout · L11Prompt | lane overlay (scrim + drawn card/panel) → B action sheet | L11 shared chrome (all lane pages) |
| `L11Checkout/Chrome.swift:673` | L11Checkout · L11Prompt | lane overlay (scrim + drawn card/panel) → A alert | L11 shared chrome (all lane pages) |
| `L11Checkout/Sheets.swift:725` | L11Checkout · L11DialogOverlay | lane overlay (scrim + drawn card/panel) → A alert | L11 shared chrome (all lane pages) |
| `L12Passes/Chrome.swift:722` | L12Passes · L12DialogCover | lane overlay (scrim + drawn card/panel) → A alert | L12 shared chrome (all lane pages) |
| `L12Passes/Chrome.swift:876` | L12Passes · L12DragSheet | lane overlay (scrim + drawn card/panel) → C medium sheet | L12 shared chrome (all lane pages) |
| `L12Passes/LibraryScreen.swift:619` | L12Passes · L12LibraryDragSheet | lane overlay (scrim + drawn card/panel) → C medium sheet | L12 shared chrome (all lane pages) |
| `L12Passes/MarketScreen.swift:64` | L12Passes · MarketScreen | lane overlay (scrim + drawn card/panel) → B action sheet | L12 shared chrome (all lane pages) |
| `L12Passes/ParticipationDetailScreen.swift:791` | L12Passes · L12CancelSignupDialog | lane overlay (scrim + drawn card/panel) → A alert | L12 shared chrome (all lane pages) |
| `L13Orders/L13PublishedCoupons.swift:258` | L13Orders · L13PublishedCouponsView.sheetLayer | lane overlay (scrim + drawn card/panel) → C medium sheet | L13 shared chrome (all lane pages) |
| `L13Orders/Screen.swift:172` | L13Orders · L13Overlay | lane overlay (scrim + drawn card/panel) → A alert | L13 shared chrome (all lane pages) |
| `L13Orders/Screen.swift:187` | L13Orders · L13Overlay | lane overlay (scrim + drawn card/panel) → B action sheet | L13 shared chrome (all lane pages) |
| `L13Orders/Screen.swift:281` | L13Orders · L13SheetStack | lane overlay (scrim + drawn card/panel) → C medium sheet | L13 shared chrome (all lane pages) |
| `L13Orders/Screen.swift:352` | L13Orders · L13SheetHost | lane overlay (scrim + drawn card/panel) → B action sheet | L13 shared chrome (all lane pages) |
| `L13Orders/TicketViews.swift:2195` | L13Orders · L13CoverHost | lane overlay (scrim + drawn card/panel) → B action sheet | L13 shared chrome (all lane pages) |
| `L13Orders/TicketViews.swift:2208` | L13Orders · L13CoverHost | lane overlay (scrim + drawn card/panel) → C medium sheet | L13 shared chrome (all lane pages) |
| `L13Orders/TicketViews.swift:2407` | L13Orders · L13CoverHost.dialog | lane overlay (scrim + drawn card/panel) → A alert | L13 shared chrome (all lane pages) |
| `L14Wallet/L14Chrome.swift:894` | L14Wallet · L14DialogLayer | lane overlay (scrim + drawn card/panel) → A alert | L14 shared chrome (all lane pages) |
| `L14Wallet/L14Sheets.swift:290` | L14Wallet · L14MoreMenu | lane overlay (scrim + drawn card/panel) → B action sheet | L14 shared chrome (all lane pages) |
| `L14Wallet/L14Sheets.swift:363` | L14Wallet · L14SheetStack | lane overlay (scrim + drawn card/panel) → C/D sheet (by item) | L14 shared chrome (all lane pages) |
| `L15Account/AccountSupport.swift:526` | L15Account · AccountChromeModifier | lane overlay (scrim + drawn card/panel) → A alert | L15 shared chrome (all lane pages) |
| `L15Account/AccountSupport.swift:545` | L15Account · AccountChromeModifier | lane overlay (scrim + drawn card/panel) → B action sheet | L15 shared chrome (all lane pages) |
| `L15Account/AccountSupport.swift:571` | L15Account · AccountSheetLevel | lane overlay (scrim + drawn card/panel) → C/D sheet (by item) | L15 shared chrome (all lane pages) |
| `L15Account/AddressScreens.swift:942` | L15Account · LaneLevel | lane overlay (scrim + drawn card/panel) → D tall sheet | L15 shared chrome (all lane pages) |
| `L15Account/AddressScreens.swift:949` | L15Account · LaneLevel | lane overlay (scrim + drawn card/panel) → B action sheet | L15 shared chrome (all lane pages) |
| `L15Account/AddressScreens.swift:962` | L15Account · LaneLevel | lane overlay (scrim + drawn card/panel) → A alert | L15 shared chrome (all lane pages) |
| `L15Account/AddressScreens.swift:977` | L15Account · LaneLevel | lane overlay (scrim + drawn card/panel) → C medium sheet | L15 shared chrome (all lane pages) |
| `L16Growth/ComplaintPage.swift:272` | L16Growth · ComplaintPage.historyMenu | lane overlay (scrim + drawn card/panel) → B action sheet | L16 shared chrome (all lane pages) |
| `L16Growth/L16Chrome.swift:1039` | L16Growth · L16ShareLayer | lane overlay (scrim + drawn card/panel) → C medium sheet | L16 shared chrome (all lane pages) |
| `L16Growth/L16Chrome.swift:1161` | L16Growth · L16DialogView | lane overlay (scrim + drawn card/panel) → A alert | L16 shared chrome (all lane pages) |
| `L16Growth/ReportPages.swift:75` | L16Growth · L16MotionSheet | lane overlay (scrim + drawn card/panel) → C/D sheet (by item) | L16 shared chrome (all lane pages) |
| `L17Topics/Chrome.swift:562` | L17Topics · L17HostLevel | lane overlay (scrim + drawn card/panel) → C/D sheet (by item) | L17 shared chrome (all lane pages) |
| `L17Topics/Chrome.swift:614` | L17Topics · L17DialogLayer | lane overlay (scrim + drawn card/panel) → A alert | L17 shared chrome (all lane pages) |
| `L17Topics/Chrome.swift:639` | L17Topics · L17MenuSheet | lane overlay (scrim + drawn card/panel) → B action sheet | L17 shared chrome (all lane pages) |
| `L17Topics/MyTemplates.swift:220` | L17Topics · L17MyTemplates | lane overlay (scrim + drawn card/panel) → B action sheet | L17 shared chrome (all lane pages) |
| `L17Topics/MyTemplates.swift:225` | L17Topics · L17MyTemplates | lane overlay (scrim + drawn card/panel) → A alert | L17 shared chrome (all lane pages) |
| `L17Topics/Sheets.swift:628` | L17Topics · L17StageLevel | lane overlay (scrim + drawn card/panel) → C/D sheet (by item) | L17 shared chrome (all lane pages) |
| `L17Topics/Sheets.swift:660` | L17Topics · L17StageMenu | lane overlay (scrim + drawn card/panel) → B action sheet | L17 shared chrome (all lane pages) |
| `L17Topics/Topics.swift:3170` | L17Topics · L17CharacterCard | lane overlay (scrim + drawn card/panel) → C medium sheet | L17 shared chrome (all lane pages) |
| `L17Topics/TopicsFidKit.swift:786` | L17Topics · L17TdPoster | lane overlay (scrim + drawn card/panel) → D tall sheet | L17 shared chrome (all lane pages) |
| `L18Publish/Chrome.swift:239` | L18Publish · L18MenuSheet | lane overlay (scrim + drawn card/panel) → B action sheet | L18 shared chrome (all lane pages) |
| `L18Publish/Chrome.swift:262` | L18Publish · L18DialogCard | lane overlay (scrim + drawn card/panel) → A alert | L18 shared chrome (all lane pages) |
| `L18Publish/Chrome.swift:479` | L18Publish · L18SheetLevel | lane overlay (scrim + drawn card/panel) → C/D sheet (by item) | L18 shared chrome (all lane pages) |
| `L18Publish/Chrome.swift:675` | L18Publish · L18ActionList | lane overlay (scrim + drawn card/panel) → B action sheet | L18 shared chrome (all lane pages) |
| `L18Publish/GameImportScreen.swift:322` | L18Publish · GameImportScreen | lane overlay (scrim + drawn card/panel) → A alert | L18 shared chrome (all lane pages) |
| `L18Publish/TopicEditorKit.swift:516` | L18Publish · L18TopicEdDialog | lane overlay (scrim + drawn card/panel) → A alert | L18 shared chrome (all lane pages) |
| `L18Publish/TopicEditorKit.swift:537` | L18Publish · L18TopicEdActionSheet | lane overlay (scrim + drawn card/panel) → B action sheet | L18 shared chrome (all lane pages) |
| `L18Publish/TopicEditorScreen.swift:5430` | L18Publish · L18MotionSheet | lane overlay (scrim + drawn card/panel) → C medium sheet | L18 shared chrome (all lane pages) |
| `L19Games/L19AuditOverlay.swift:214` | L19Games · L19AuditOverlay.auditSheet | lane overlay (scrim + drawn card/panel) → C medium sheet | L19 shared chrome (all lane pages) |
| `L19Games/L19Chrome.swift:375` | L19Games · L19DialogCard | lane overlay (scrim + drawn card/panel) → A alert | L19 shared chrome (all lane pages) |
| `L19Games/L19Chrome.swift:1026` | L19Games · L19PosterCard | lane overlay (scrim + drawn card/panel) → C medium sheet | L19 shared chrome (all lane pages) |
| `L19Games/L19Root.swift:92` | L19Games · L19Stage.stage | lane overlay (scrim + drawn card/panel) → E full-screen cover | L19 shared chrome (all lane pages) |
| `L19Games/L19Root.swift:234` | L19Games · L19SheetLevel | lane overlay (scrim + drawn card/panel) → C/D sheet (by item) | L19 shared chrome (all lane pages) |
| `L19Games/L19Sheets.swift:705` | L19Games · L19MotionSheet | lane overlay (scrim + drawn card/panel) → C medium sheet | L19 shared chrome (all lane pages) |
| `L19Games/L19Xmas.swift:826` | L19Games · L19XmasHunt.book | lane overlay (scrim + drawn card/panel) → C medium sheet | L19 shared chrome (all lane pages) |
| `L20Play/Chrome.swift:1032` | L20Play · PlaySheetLevel | lane overlay (scrim + drawn card/panel) → D tall sheet | L20 shared chrome (all lane pages) |
| `L20Play/Chrome.swift:1104` | L20Play · DialogCard | lane overlay (scrim + drawn card/panel) → A alert | L20 shared chrome (all lane pages) |
| `L20Play/Explore.swift:1199` | L20Play · LaneMenu | lane overlay (scrim + drawn card/panel) → B action sheet | L20 shared chrome (all lane pages) |
| `L20Play/Explore.swift:1258` | L20Play · LaneLevel | lane overlay (scrim + drawn card/panel) → D tall sheet | L20 shared chrome (all lane pages) |

### Not converted (kept on purpose)

| file | what | why |
|---|---|---|
| `L06Messages/ChatView.swift`, `L01Frame/L01Channel.swift` | long-press lift menus (message / channel) | context menus anchored to the pressed row; not A–F pop-ups |
| `L10Teams/TopicStoryView.swift` playMenu | long-press lift menu | same |
| `L17Topics/TemplatesFidFlip.swift`, `TopicsFidKit.swift` `L17TdChapterFlip`, `Topics.swift` chapter flip | in-place card flip viewers | hero flip from the tapped card (E-style viewer drawn in place) |
| `L19Games/L19TurnNav.swift` `L19TurnSheet` | turn-by-turn panel | it is the `play-nav` page body (F) and an in-map state |
| `L20Play/Chrome.swift` `SealCeremony`, `L19Games` `L19SealCeremony` | auto-dismissing stamp animation | not interactive; dismisses itself |
| `L18Publish/TopicEditorScreen.swift` `publishingMask` | progress HUD | not a pop-up |
| `App/` | already system `.sheet` / `.confirmationDialog` / `.alert` from the 12-18 migration | `App/CityKit` roam is qa-roam-map's |

## Open questions / known gaps

1. Info-only alerts: some lanes still use an A alert for a notice that has only one button (for example the L18 game-import failure, the L18 create-node-game info dialog and the L09 settlement ledger notice (which also fires during a sheet dismiss)). Should these become toasts?
2. Standard (non-tall) sheets in L08 `L08DragSheet` have no ×; they dismiss by swipe or by their own buttons.
3. 再想想 / 取消 buttons inside D forms close directly and do not go through the dirty guard. The guard only covers swipe and ×.
4. Host actions do not call `onClose`. Every converted caller was checked to clear its own state, but earlier-lane callers were only spot-checked.
5. L13 menu items marked `closes: false` now always close the menu, because system action sheets always close.
6. A close-then-open swap between two different presenters is delayed only for the L19 poster → share hand-off. Other swaps rely on the hosts waiting for the closing sheet; this covers A and B only, not sheets, so a sheet opened in the same tick as a sibling closes may need the same delay (seen in the L19 audit 背包 button). Root-level share sheets opened while a sheet is already up still conflict in L08 (share after a menu).
7. L16 report and appeal stacks and the L18 topic-editor `sheetBehind` stack render as nested native sheets. A sheet behind a share is not kept mounted. This matches the old visual, but the lower sheet re-presents when the share opens.

8. L19: the seal result is a full-screen cover on the stage. If a seal fires while an L19 sheet or the poster sheet is up, the stage can't present over it until that sheet closes.
9. L17: `L17TdPoster` (C/D sheet) opens its 分享到 menu through the lane host. That works because B is presented from the topmost view controller, but a non-menu lane sheet opened from the poster would conflict.

## Evidence

- Compile green: [cheinui-compile run 50490954907](https://github.com/XXsocietyee/chein-app/actions/runs/50490954907) at `26864e2e5`, which has all lane commits and the compile fixes. HEAD code (`3c9c88324`, seal cover session) is also green: [run 50497574700](https://github.com/XXsocietyee/chein-app/actions/runs/50497574700). The previous failing run had errors in L11, L14 and L16, from shared helpers removed with the old drag engines; they are restored.
- Contract checks: not run locally, because `pytest` is not installed and the lane keeps local tooling light. No tolerated failures were added.
- No simulator screenshots, per the lane rules.

## Mini-program issues found

None. This lane changed only how pop-ups are presented (alert, dialog, sheet, cover). It changed no data shapes, API calls or flows, so there was nothing to check against the mini-program.
