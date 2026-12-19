# Native pop-up inventory (A–F rule)

Branch `cursor/popup-kit`. Rule: `handoff/LANE-POPUPS-TALL.md` §1 on `origin/proto/popups-tall` (Apple HIG modality /
sheets / alerts / action sheets). Kit: `CheinUI/Sources/CheinDesign/CheinPresentation.swift`.

Scope: every `.sheet(`, `.fullScreenCover(`, `.alert(`, `.confirmationDialog(` and `presentationDetents(` line in
`CheinUI/Sources` and `App/`. Line numbers are from the branch base `1941667b6`. A `presentationDetents` line gets
its own row even when it belongs to a `.sheet` listed just above it.

Types: **A** centred alert · **B** action sheet · **C** medium sheet · **D** tall sheet · **E** full-screen cover ·
**F** push · **toast** = information that should not be a pop-up. "inert" = a detent modifier inside a lane's own
custom sheet overlay, where it has no effect.

## Summary

### CheinUI/Sources — 69 sites (migrated on this branch)

Status: 25 migrated (the L12 gift menu moved to B in the App pass), 34 already correct, 10 left for the owner.

| Type | Before | After |
|---|---|---|
| A | 3 | 2 |
| B | 1 | 1 |
| C | 32 | 26 |
| D | 8 | 15 |
| D (system default large) | 12 | 10 |
| E | 8 | 9 |
| toast | 0 | 1 |
| platform fallback | 5 | 5 |
| **Total** | 69 | 69 |

### App/ — 427 sites (migrated in the second pass)

The brief scopes migration to the CheinUI feature folders (L01–L20). `App/` is the older UIKit-era app
(`CY*` design system, 3 files import CheinDesign). The owner's follow-up brief put its wrong-kind rows in scope.
Status: 141 mismatches → 132 migrated, 6 kept for the owner (KEPT rows), 1 already correct (an inventory error) and
2 unused components; 286 were already correct. The "Correct per rule" column is now the shipped state apart from
the KEPT rows. More sites found while migrating are listed at the end.

| Type | Before | Correct per rule (now shipped) |
|---|---|---|
| A | 7 | 25 |
| B | 39 | 31 |
| C | 182 | 92 |
| D | 158 | 231 |
| D (system default large) | 3 | 0 |
| E | 5 | 19 |
| toast | 0 | 2 |
| conditional / mixed | 19 | 13 |
| n/a | 14 | 14 |
| **Total** | 427 | 427 |

Not in scope (no native presentation API, so not listed): the lanes' own sheet overlays — `L05SheetHost`,
`L08DragSheet`, `L11SheetStage`, `L12MenuLayer` / `L12DragSheet`, `L13SheetStack`, `L16SheetHost`, `l18Stage`,
the L20 drag sheet, `DiscordFingerSheet`, `LaneCard` in L15 — and the `.sheet(` enum case in
`L15Account/AddressScreens.swift:844/911`.

## CheinUI/Sources

| Site | Shows | Current | Correct | Status | Why |
|---|---|---|---|---|---|
| `CheinUI/Sources/CheinDesign/CheinComponents.swift:410` | platform support WeChat ID, 返回 / 复制 | A | C (or A) | AMBIGUOUS | Informs + one copy action; CheinDesign is frozen, left as is — owner call |
| `CheinUI/Sources/L01Frame/L01BPictures.swift:139` | profile backdrop picker: upload + 6 presets + reset | C | C | OK | Small picker ≤ 6 options |
| `CheinUI/Sources/L01Frame/L01Home.swift:39` | city sheet (current, ≤3 recent, 6 hot, 全部城市) | C | C | OK | Small picker; A–Z list is a separate page |
| `CheinUI/Sources/L01Frame/L01Home.swift:497` | detents of the city sheet above | C | C | OK | Same sheet |
| `CheinUI/Sources/L01Frame/L01Me.swift:133` | presents the backdrop picker (L01BPictures) | C | C | OK | Same sheet as L01BPictures:139 |
| `CheinUI/Sources/L01Frame/L01PostFeed.swift:1077` | feed photo viewer | E | E | OK | Photo viewer is immersive |
| `CheinUI/Sources/L01Frame/L01PostFeed.swift:1081` | macOS fallback of the viewer | sheet | E | OK | Platform fallback (no cover on macOS) |
| `CheinUI/Sources/L01Frame/L01PostFeed.swift:1187` | QR-in-image result, single 知道了 | A | toast | **MIGRATED** | Info-only alert → `CheinToastStack` inside the viewer |
| `CheinUI/Sources/L01Frame/L01Roam.swift:214` | city sheet (same view as L01Home) | C | C | OK | Small picker |
| `CheinUI/Sources/L02Discover/L02MISheets.swift:55` | `l02miSheetChrome` helper (merchant sheets) | C/D | C/D | **MIGRATED** | Helper now `cheinPresentation(full ? .tall : .medium)`; industry picker (18 chips) `full: true` → D |
| `CheinUI/Sources/L02Discover/Merchant.swift:108` | merchant onboarding sheets: industry, hours, place search, claim | C + D | D | **MIGRATED** | Industry multi-pick of 18 → D; others already D |
| `CheinUI/Sources/L02Discover/OfficialOps.swift:508` | host-console privacy consent card | C (medium only) | C | **MIGRATED** | Short card; kit adds grabber + large detent |
| `CheinUI/Sources/L02Discover/OfficialOps.swift:844` | detents of the consent card | C | C | **MIGRATED** | `.cheinPresentation(.medium)` |
| `CheinUI/Sources/L02Discover/Scan.swift:53` | live camera QR scanner (NativeQRScanner) | sheet (large) | E | **MIGRATED** | Camera / scan → `cheinCover(showsClose: false)`; scanner keeps its own Cancel |
| `CheinUI/Sources/L02Discover/Scan.swift:61` | scanned-code entry landing (topic / club entry) | sheet (large) | D | **MIGRATED** | Detail content → `cheinSheet(item:kind: .tall)` |
| `CheinUI/Sources/L03RoamLive/L03Chrome.swift:108` | `l03DetentLarge` helper | C/D | — | OK | No callers |
| `CheinUI/Sources/L03RoamLive/RoamWalkLiveView.swift:152` | nearby places list (open-ended) | C | D | **MIGRATED** | List usually > 6 rows |
| `CheinUI/Sources/L03RoamLive/RoamWalkLiveView.swift:462` | detents of the places list | C | D | **MIGRATED** | `.cheinPresentation(.tall)` |
| `CheinUI/Sources/L04Passport/L04CityStampCamera.swift:108` | system camera for the city stamp | E | E | OK | Camera |
| `CheinUI/Sources/L04Passport/ToolsPages.swift:1733` | Y/M/D wheel date picker | C (medium only) | C | OK | Small picker; a wheel has no use for large |
| `CheinUI/Sources/L05Journey/AlbumStamps.swift:684` | system camera for journey stamps | E | E | OK | Camera |
| `CheinUI/Sources/L05Journey/Chrome.swift:889` | `l05Detent` helper | C/D | — | OK | No callers (L05 sheets are the custom `L05SheetHost`) |
| `CheinUI/Sources/L06Messages/IMListView.swift:276` | collaboration invite card: accept / decline / close | C (medium only) | C | **MIGRATED** | Short card; kit container (grabber, large) |
| `CheinUI/Sources/L06Messages/IMListView.swift:288` | detents of the invite card | C | C | **MIGRATED** | `.cheinPresentation(.medium)` |
| `CheinUI/Sources/L07Discord/Catalog.swift:116` | invite friends (search + list) / server setup checklist | sheet (large) wrapping a custom finger sheet | D | AMBIGUOUS | System sheet hosts the lane's own drag sheet (double container) — owner call |
| `CheinUI/Sources/L07Discord/Chrome.swift:66` | `discordSheetDetents` (share row of 5) | C/D | C/D | **MIGRATED** | Helper now from the kit; share stays C |
| `CheinUI/Sources/L08Clubs/ClubRest.swift:890` | badge sheets: create form / grant to members | C (create) + D (grant) | D | **MIGRATED** | Create badge is a form → D |
| `CheinUI/Sources/L08Clubs/ClubRest.swift:892` | detents of the badge sheets | C/D | D | **MIGRATED** | `.cheinPresentation(.tall)` |
| `CheinUI/Sources/L08Clubs/ClubRest.swift:1404` | roster search (search + team list) | C | D | **MIGRATED** | Search + list picker |
| `CheinUI/Sources/L08Clubs/ClubRest.swift:1412` | detents of the roster search | C | D | **MIGRATED** | `.cheinPresentation(.tall)` |
| `CheinUI/Sources/L09ClubOffice/CheckinScreen.swift:197` | host-provided sign-in | sheet (large) | D | OK | Sign-in form at system large; content from the host app |
| `CheinUI/Sources/L09ClubOffice/CustomerDetailScreen.swift:184` | host-provided sign-in | sheet (large) | D | OK | Same |
| `CheinUI/Sources/L09ClubOffice/CustomersScreen.swift:209` | host-provided sign-in | sheet (large) | D | OK | Same |
| `CheinUI/Sources/L09ClubOffice/DirectorScreen.swift:62` | director forms: release chapter, etc. | D | D | OK | Forms; container via `officeFullSheet` (kit) |
| `CheinUI/Sources/L09ClubOffice/EventOpsScreen.swift:240` | host-provided sign-in | sheet (large) | D | OK | Same as Checkin |
| `CheinUI/Sources/L09ClubOffice/EventOpsScreen.swift:266` | cancel-session form | D | D | OK | Form |
| `CheinUI/Sources/L09ClubOffice/GovernanceScreen.swift:157` | host-provided sign-in | sheet (large) | D | OK | Same |
| `CheinUI/Sources/L09ClubOffice/OfficeChrome.swift:168` | share: system share + 5 targets | D | C | **MIGRATED** | Six share choices fit half the screen |
| `CheinUI/Sources/L09ClubOffice/OfficeChrome.swift:1092` | `officeFullSheet` helper | D | D | **MIGRATED** | Helper now `cheinPresentation(.tall)` |
| `CheinUI/Sources/L09ClubOffice/PayoutScreen.swift:111` | host-provided sign-in | sheet (large) | D | OK | Same |
| `CheinUI/Sources/L09ClubOffice/SettlementScreen.swift:103` | host-provided sign-in | sheet (large) | D | OK | Same |
| `CheinUI/Sources/L09ClubOffice/WorkbenchScreen.swift:70` | host-provided sign-in | sheet (large) | D | OK | Same |
| `CheinUI/Sources/L10Teams/Support.swift:1105` | `l10Detents` helper | C/D | — | OK | No callers |
| `CheinUI/Sources/L11Checkout/ActivityDetailView.swift:848` | review compose | D (inert) | D | OK | Inside the custom `L11SheetStage`; the detent line has no effect |
| `CheinUI/Sources/L11Checkout/Catalog.swift:133` | my orders (host-provided) | sheet (large) | D | OK | List at system large |
| `CheinUI/Sources/L11Checkout/Catalog.swift:157` | orders routed page in a cover | E | F | AMBIGUOUS | A page with its own navigation; push would nest a NavigationStack — owner call |
| `CheinUI/Sources/L11Checkout/Catalog.swift:159` | macOS fallback of the above | sheet | F | AMBIGUOUS | Same |
| `CheinUI/Sources/L11Checkout/Chrome.swift:1242` | share row | C (inert) | C | OK | Custom `L11SheetStage` |
| `CheinUI/Sources/L11Checkout/ParticipantPickView.swift:289` | participant form | D (inert) | D | OK | Custom `L11SheetStage` |
| `CheinUI/Sources/L12Passes/Catalog.swift:41` | topic routed page in a cover | E | F | AMBIGUOUS | Same as L11 Catalog:157 |
| `CheinUI/Sources/L12Passes/Catalog.swift:43` | macOS fallback | sheet | F | AMBIGUOUS | Same |
| `CheinUI/Sources/L12Passes/Chrome.swift:1079` | `l12Sheet` helper (gift menu, gift done) | C (inert) | B / C | AMBIGUOUS | Rendered by custom `L12MenuLayer`; gift menu (resend / revoke / cancel) is really B |
| `CheinUI/Sources/L13Orders/Screen.swift:29` | projects routed page in a cover | E | F | AMBIGUOUS | Same as L11 Catalog:157 |
| `CheinUI/Sources/L13Orders/Screen.swift:31` | macOS fallback | sheet | F | AMBIGUOUS | Same |
| `CheinUI/Sources/L15Account/DeregisterScreen.swift:112` | ticket wallet page in a cover | E | F | AMBIGUOUS | Same as L11 Catalog:157 |
| `CheinUI/Sources/L15Account/DeregisterScreen.swift:114` | macOS fallback | sheet | F | AMBIGUOUS | Same |
| `CheinUI/Sources/L16Growth/L16Chrome.swift:1415` | `l16SheetChrome` helper | C/D | — | OK | No callers (L16 sheets are the custom `L16SheetHost`) |
| `CheinUI/Sources/L17Topics/Chrome.swift:727` | `L17Detent` full branch | D | D | **MIGRATED** | Helper now from the kit |
| `CheinUI/Sources/L17Topics/Chrome.swift:731` | `L17Detent` medium branch | C | C | **MIGRATED** | Helper now from the kit |
| `CheinUI/Sources/L17Topics/MyTemplates.swift:213` | template row menu | B | B | MIGRATED (kit `cheinActions`, system dialog) | Choices about the row |
| `CheinUI/Sources/L17Topics/MyTemplates.swift:221` | delete template confirm | A | A | MIGRATED (kit `cheinAlert`, system alert) | Destructive confirm |
| `CheinUI/Sources/L17Topics/TemplatesFidShelf.swift:163` | publish chooser (2 options) / create-theme form | C / D | C / D | OK | Picker of 2 → C; form → D |
| `CheinUI/Sources/L18Publish/Chrome.swift:267` | menu sheet | C (inert) | B | OK | Custom `l18Stage`; content already a row menu |
| `CheinUI/Sources/L18Publish/Chrome.swift:346` | share sheet | C (inert) | C | OK | Custom `l18Stage` |
| `CheinUI/Sources/L18Publish/Chrome.swift:421` | `l18Sheet` helper | C/D (inert) | C/D | OK | Custom `l18Stage` |
| `CheinUI/Sources/L18Publish/GameImportScreen.swift:342` | category picker (tabs × ≤3) / upload source | C (fitted) | C | **MIGRATED** | Short pickers; grabber was hidden |
| `CheinUI/Sources/L18Publish/GameImportScreen.swift:1177` | fitted-height detent | C | C | **MIGRATED** | Grabber now visible |
| `CheinUI/Sources/L20Play/Chrome.swift:1426` | 23 play sheets (rules, appeal, merchant, explore …) | D (inert) | C/D | OK | Rendered by the lane's custom drag sheet, not a system sheet |
| `CheinUI/Sources/L20Play/L20PoiLive.swift:97` | POI camera | E | E | OK | Camera |

## App/

| Site | Shows | Current | Correct | Status | Why |
|---|---|---|---|---|---|
| `App/ActiveSessionMiniBar.swift:299` | expanded active-session HUD from mini bar | E | E | OK | immersive in-game HUD, zoom transition |
| `App/ActivityAddToCalendar.swift:48` | system EventKit calendar event editor | D | D | OK | system form editor, full height |
| `App/ActivityAddToCalendar.swift:51` | detents for calendar event editor | D | D | OK | form editor needs large |
| `App/ActivityDetailView.swift:64` | guest LoginView sign-in | D | D | OK | sign-in form |
| `App/ActivityHostCancelView.swift:119` | host cancel-activity preview/confirm list | C | D | MIGRATED | list form with refund preview, states; scrolls at medium |
| `App/AIGuide/AIGuideSheet.swift:85` | AI guide journal + prompt lines list | C | D | MIGRATED | growing list of guide entries scrolls |
| `App/AISafetyPrecheckGate.swift:157` | AI safety blocking report issue list | C | D | MIGRATED | issue list, variable length; scrolls |
| `App/AISafetyPrecheckGate.swift:159` | detents for AI safety report | C | D | MIGRATED | issue list, variable length; scrolls |
| `App/ApprovedReleaseOriginalRecovery.swift:175` | release original recovery records | D | D | OK | records list, content heavy |
| `App/ApprovedReleaseOriginalRecovery.swift:233` | saved release summary result | D | D | OK | detail summary view |
| `App/ApprovedReleasePreparationView.swift:103` | publish confirmation with release summary form | C | D | MIGRATED | summary section form, multi-row; scrolls at medium |
| `App/ApprovedTopicReviewRequestView.swift:100` | submit-for-review confirmation with summary | C | D | MIGRATED | summary form plus body text; scrolls at medium |
| `App/ApprovedTopicSelectedCoverSection.swift:44` | owned topic cover image viewer | D | E | MIGRATED | photo viewer belongs full-screen |
| `App/BundleAppealView.swift:76` | appeal reason picker (2 options) | C | C | OK | small picker ≤6 options |
| `App/BundleDetailView.swift:179` | bundle order summary + pay | C | C | OK | compact purchase summary, grows to large |
| `App/CastViews.swift:264` | cast member card with clues list | C | D | MIGRATED | clue list scrolls; medium-only traps content |
| `App/CatalogShareCardView.swift:320` | system share activity sheet for image | C | C | OK | system share sheet half height |
| `App/CatalogShareCardView.swift:323` | detents for system share sheet | C | C | OK | system share sheet half height |
| `App/ChannelRedeemSheet.swift:58` | channel redeem code input | C | C | OK | one-line input |
| `App/ChapterStoryView.swift:787` | story tasks list with nav links | C | D | MIGRATED | task list >6 rows, pushes details |
| `App/ChapterStoryView.swift:809` | detents for story tasks list | C | D | MIGRATED | task list >6 rows, pushes details |
| `App/CharacterCardReadbackView.swift:84` | LoginView sign-in | sheet (default=large, no detent) | D | OK | sign-in form; default large matches |
| `App/CityKit/CityMonoScreen.swift:294` | city-mono game sheet router (today/goals/search…) | conditional (per-route) | conditional | MIGRATED | search+list route at medium should be large |
| `App/CityKit/CityMonoSheets.swift:148` | city-mono sheet chrome helper (default medium/large) | conditional (caller) | conditional | OK | helper; callers pass detents |
| `App/CityKit/CityPropertySheet.swift:46` | property card over map, height+large | C | C | OK | map-peek info card, expandable |
| `App/CityKit/CityPropertySheet.swift:52` | claim place with photo upload | D | D | OK | multistep claim form |
| `App/CityKit/CityPropertySheet.swift:55` | place challenge sheet | D | D | OK | content-heavy challenge flow |
| `App/CityKit/CityPropertySheet.swift:61` | shield sheet, fitted height | C | C | OK | short fitted card |
| `App/CityKit/CityPropertySheet.swift:64` | property upgrade sheet | C | C | OK | short upgrade card |
| `App/CityKit/CityPropertySheet.swift:68` | place-gone empty line | C | C | OK | one-line info, fitted height |
| `App/CityKit/CityRoamRootView.swift:138` | CitySheetHost property/claim/challenge router | conditional (per-route) | conditional | OK | detents set per route inside host |
| `App/CityPlayerValuePanel.swift:72` | confirm bind POI review | B | B | OK | choice about action just started |
| `App/ClubChannelMessagingView.swift:249` | channel tools: search/pins/progress | conditional (search D, else C) | D | MIGRATED | pins/progress lists scroll; should be large |
| `App/ClubChannelMessagingView.swift:263` | report community member form | C | D | MIGRATED | report form belongs tall |
| `App/ClubDirectorTeamSheet.swift:139` | director team progress list | C | D | MIGRATED | member/team list scrolls |
| `App/ClubGovernanceCommandForm.swift:216` | destructive consequence confirm sheet | C | A | MIGRATED | irreversible destructive confirm |
| `App/ClubGovernanceViews.swift:885` | command form editor; group code medium | conditional (code C, else D) | conditional | OK | form large; group code half |
| `App/ClubGovernanceViews.swift:2146` | topic quick "more" link cards | C | D | MIGRATED | several link groups, scrolls at medium |
| `App/ClubGovernanceViews.swift:2586` | club operating rules text | C | D | MIGRATED | rules/terms text belongs tall |
| `App/ClubGovernanceViews.swift:2635` | topic session picker list | C | D | MIGRATED | session list may exceed 6 rows |
| `App/ClubGovernanceViews.swift:2908` | issue group code form | C | C | OK | group code half sheet can grow |
| `App/ClubHomeView.swift:297` | AI club design sheet | D | D | OK | content-heavy compose |
| `App/ClubKit/ClubMemberActionKit.swift:137` | ClubConsequenceSheet destructive confirm | C | A | MIGRATED | irreversible destructive confirm |
| `App/ClubMerchantDiscoveryView.swift:78` | merchant profile detail | D | D | OK | merchant details |
| `App/ClubPostImageGallery.swift:76` | club post image preview | D | E | MIGRATED | photo viewer belongs full-screen |
| `App/ClubProfileChoiceEditor.swift:87` | club type/direction choice picker (6) | C | C | OK | small picker ≤6 options |
| `App/ClubTopicGenericOpsSheet.swift:49` | topic generic ops form | C | D | MIGRATED | multi-field form belongs tall |
| `App/CooperationBrowserView.swift:147` | coop flow request preview | D | D | OK | detail preview |
| `App/CouponManagementView.swift:191` | coupon detail view | C | D | MIGRATED | detail content belongs tall |
| `App/CouponManagementView.swift:197` | coupon create editor | D | D | OK | form editor |
| `App/CouponManagementView.swift:551` | coupon validity date range editor | C | C | OK | two toggles + date pickers |
| `App/CreatorMaintenanceViews.swift:149` | compose creator ticket | D | D | OK | compose form |
| `App/CreatorMaintenanceViews.swift:356` | close ticket resolution form | D | D | OK | form |
| `App/DesignFixtures/IAFixtures.swift:78` | fixture placeholder text | C | C | OK | single text fixture |
| `App/DesignFixtures/ParityShotsFixtures.swift:332` | fixture orientation punch sheet | C (detents inside view) | C | OK | punch card sets medium/large inside |
| `App/DesignSystem/CYCelebrationShare.swift:97` | celebration share card preview | D | D | OK | large image card + actions |
| `App/DesignSystem/CYCelebrationViews.swift:241` | roam summary celebration | D | D | OK | summary content heavy |
| `App/DesignSystem/CYConfirmSheet.swift:162` | generic confirm sheet with consequences | C | A | MIGRATED | decision confirm belongs centred alert |
| `App/DesignSystem/CYDSControls.swift:563` | info sheet, one "Got it" button | C | toast | UNUSED — no callers, no change | inform-only, single dismiss button |
| `App/DesignSystem/CYDSDialogSheet.swift:1104` | full-screen prompt icon/title/2 buttons | E | A | UNUSED — no callers, no change | short decision prompt, not immersive |
| `App/DesignSystem/CYDSPhotoCard.swift:923` | badge detail with note input | C | D | MIGRATED | scrolling detail plus input bar |
| `App/DesignSystem/CYDSPopups.swift:370` | generic popup card, caller detents | conditional (caller) | conditional | OK | infrastructure; callers choose |
| `App/DesignSystem/CYDSPopups.swift:562` | content-fit sheet detent modifier | C | C | OK | fitted height, capped |
| `App/DesignSystem/CYDSPopups.swift:1139` | floating card sheet via transparent cover | E | conditional (C/D sheet) | MIGRATED | card sheet faked with fullScreenCover |
| `App/DesignSystem/CYDSPopups.swift:1741` | CYSheetStack nav root (default half/full) | conditional (caller) | conditional | OK | infrastructure; callers choose |
| `App/DesignSystem/CYDSPopups.swift:1966` | layered sheet modifier | conditional (caller) | conditional | OK | infrastructure; caller detents |
| `App/DesignSystem/CYDSPopups.swift:1976` | detents for layered sheet | conditional (caller) | conditional | OK | infrastructure; caller detents |
| `App/DesignSystem/CYDSPopups.swift:2016` | full-screen glass cover container | E | E | OK | camera/immersive covers |
| `App/DesignSystem/CYGoHold.swift:39` | confirm start roam "go" | B | B | OK | choice about action just started |
| `App/DesignSystem/CYLiquidPopups.swift:474` | search sheet with results | D | D | OK | search+list picker |
| `App/DesignSystem/CYMapChrome.swift:357` | map bottom sheet, caller detents | conditional (C) | C | OK | map peek sheet, interactive map |
| `App/DesignSystem/CYMapChrome.swift:359` | detents for map sheet | conditional (C) | C | OK | map peek sheet, interactive map |
| `App/DesignSystem/CYPlayerKit.swift:770` | resizable player sheet, caller sizes | conditional (caller) | conditional | OK | infrastructure; fit/medium/large |
| `App/DesignSystem/CYPlayerKit.swift:788` | discard changes confirm | B | B | OK | discard draft choice |
| `App/DesignSystem/CYSheetModal.swift:116` | cySheet detents helper with selection | conditional (caller) | conditional | OK | infrastructure; default medium/large |
| `App/DesignSystem/CYSheetModal.swift:118` | cySheet detents helper | conditional (caller) | conditional | OK | infrastructure; default medium/large |
| `App/DesignSystem/CYSheetModal.swift:227` | legacy action option list in sheet | C | B | MIGRATED | action list should be confirmationDialog |
| `App/DesignSystem/CYSquareActivityPicker.swift:38` | activity picker list | C | D | MIGRATED | list picker likely >6 rows |
| `App/DesignSystem/CYSquarePostDraftsSheet.swift:78` | post drafts list | D | D | OK | list >6 rows |
| `App/DesignSystem/CYSquareShareSheet.swift:85` | square share link/copy sheet | C | C | OK | short share options |
| `App/EditorKitSheet.swift:139` | discard edits confirm | B | B | OK | discard draft choice |
| `App/EditorKitSheet.swift:211` | editor kit sheet, family sizes | conditional (caller) | conditional | OK | infrastructure; fit/medium/large |
| `App/ExternalGameImportView.swift:152` | external game runner | D | E | MIGRATED | in-game runner, immersive |
| `App/ExternalGameImportView.swift:165` | age rating gate confirm | C | A | MIGRATED | blocking confirm, short body, two buttons |
| `App/ExternalGameImportView.swift:175` | report game form | D | D | OK | report form |
| `App/ExternalGameImportView.swift:629` | block game & creator confirm | B | A | MIGRATED | irreversible destructive confirm, long message |
| `App/ExternalGameReviewScreens.swift:18` | creator monetization sheet | D | D | OK | content-heavy settings |
| `App/FreeExplorationViews.swift:1432` | play tools & lead sections | C (detents inside view) | D | MIGRATED | many sections, lists, toggles; scrolls |
| `App/FreeExploreBundleLaunchView.swift:202` | bundle cancel/exit-swap/review forms | C | D | MIGRATED | forms and review hub belong tall |
| `App/G6CapabilityViews.swift:518` | confirm new AI theme draft | B | B | OK | choice about action just started |
| `App/GlobalSearchView.swift:150` | map explorer search sheet | D | D | OK | search+list with map |
| `App/GlobalSearchView.swift:521` | detents for map explorer | D | D | OK | search+list with map |
| `App/IMConversationReadAllView.swift:132` | mark-all-read review with conversation list | C | D | MIGRATED | conversation list scrolls |
| `App/IMExpandedViews.swift:230` | contextual topic picker | D | D | OK | search+list picker |
| `App/IMExpandedViews.swift:429` | map place picker | D | D | OK | map picker needs height |
| `App/IMExpandedViews.swift:750` | map place picker for location | D | D | OK | map picker needs height |
| `App/IMExpandedViews.swift:864` | topic route picker | D | D | OK | search+list picker |
| `App/InGameChannelEntryViews.swift:97` | in-game channel message history | C | D | MIGRATED | chat history and compose scroll |
| `App/JourneyFeedbackSheet.swift:86` | feedback node search picker | C | D | MIGRATED | search+list picker of nodes |
| `App/JourneyLandingViews.swift:1034` | system share sheet for invite link | C | C | OK | system share half height |
| `App/MemberAreaPopupSurfaces.swift:969` | MemberConfirmSheet confirm/cancel | C | A | MIGRATED | decision confirm belongs centred alert |
| `App/MemberAreaPopupSurfaces.swift:1085` | MemberOptionSheet option list | C | B | MIGRATED | action choice list → confirmationDialog |
| `App/MemberHomeFixture.swift:82` | fixture alert, OK only | A | toast | KEPT — DEBUG fixture | inform-only alert, no decision |
| `App/MemberReportProgressDetailView.swift:417` | LoginView sign-in | D | D | OK | sign-in form |
| `App/MemberScoreAppealListView.swift:150` | LoginView sign-in | D | D | OK | sign-in form |
| `App/MerchantAftercareEvidenceFlow.swift:335` | evidence selection list | D | D | OK | list picker |
| `App/MerchantBrandImagesView.swift:47` | brand images editor | D | D | OK | media editor content heavy |
| `App/MerchantBundleReservationsView.swift:25` | mark reservation no-show confirm | B | A | MIGRATED | irreversible destructive confirm, single decision, not action choices |
| `App/MerchantBusinessViews.swift:1015` | customer filter form: segment, source, date, tag | C (0.62+large) | D | MIGRATED | multi-field filter form scrolls at partial height |
| `App/MerchantCampaignHistoryView.swift:76` | campaign task detail with metrics | C | D | MIGRATED | campaign details list, scrolls at medium |
| `App/MerchantChapterInvitationViews.swift:62` | content review confirm for invitation response | D | D | OK | review/confirm form |
| `App/MerchantCityAddressChoice.swift:77` | place search picker (PublishingPlacePicker) | C | D | MIGRATED | search+list picker |
| `App/MerchantCityTemplateHandoffView.swift:79` | city template handoff host | D | D | OK | content-heavy editing flow |
| `App/MerchantContentViews.swift:152` | content review confirm sheet | D | D | OK | review form |
| `App/MerchantContentViews.swift:249` | retry original station warning confirm | B | A | MIGRATED | risky single destructive confirm, not a choice list |
| `App/MerchantContentViews.swift:848` | MerchantContentReviewView own detents | C | D | MIGRATED | review form; conflicts with callers' .large |
| `App/MerchantCRMDateRangePicker.swift:37` | CRM start/end date range picker | C | C | OK | small two-field picker |
| `App/MerchantCustomerContactEntry.swift:65` | customer contact flow sheet | D | D | OK | multi-step contact form |
| `App/MerchantCustomerContactFlow.swift:110` | engagement review confirm | D | D | OK | review/confirm form |
| `App/MerchantCustomerListEngagementTools.swift:174` | save-segment engagement composer | D | D | OK | compose form |
| `App/MerchantCustomerListEngagementTools.swift:187` | engagement review confirm | D | D | OK | review/confirm form |
| `App/MerchantDecorR8Parity.swift:216` | preference multi-select, 28 toggles | C | D | MIGRATED | list >6 rows |
| `App/MerchantDecorTagEditor.swift:51` | decor tag picker | D | D | OK | tag list picker |
| `App/MerchantEngagementViews.swift:145` | engagement composer | D | D | OK | compose form |
| `App/MerchantEngagementViews.swift:151` | engagement review confirm | D | D | OK | review/confirm form |
| `App/MerchantFeaturedActivityPicker.swift:91` | featured activity picker list | D | D | OK | list picker |
| `App/MerchantInboxPreviewSection.swift:116` | clear inbox (mark read) confirm | B | B | OK | confirms action just started, reversible |
| `App/MerchantInsightRecommendationRows.swift:82` | topic recommendation card + apply | C (medium) | C | OK | one info card, one action |
| `App/MerchantMarketingView.swift:476` | prediction review sheet | D | D | OK | review form |
| `App/MerchantNPCFieldEntry.swift:44` | NPC field editor sheet | D | D | OK | edit form |
| `App/MerchantNPCGreetingPreview.swift:60` | NPC greeting preview | D | D | OK | content-heavy preview |
| `App/MerchantNPCKnowledgeDraftView.swift:43` | NPC knowledge draft editor | D | D | OK | edit form with list |
| `App/MerchantNPCMapPointView.swift:220` | manual map point entry form | D | D | OK | edit form |
| `App/MerchantNPCPresetPicker.swift:146` | preset avatar grid, 12 artworks | C | D | MIGRATED | 12 large tiles scroll at medium |
| `App/MerchantOfferWithdrawalOriginalComposition.swift:79` | offer withdrawal original flow | D | D | OK | form/review flow |
| `App/MerchantOnboardingCategoryPicker.swift:17` | industry category multi-select list | C | D | MIGRATED | server list >6 rows |
| `App/MerchantOnboardingView.swift:458` | address place search picker | C | D | MIGRATED | search+list picker |
| `App/MerchantOnboardingView.swift:839` | privacy policy legal document | C | D | MIGRATED | terms text scrolls |
| `App/MerchantOperationsEditor.swift:71` | template assist sheet | D | D | OK | compose/edit content |
| `App/MerchantOperationsEditor.swift:180` | store location place picker | C | D | MIGRATED | search+list picker |
| `App/MerchantOperatorInvitationLandingView.swift:58` | accept invitation review confirm | D | D | OK | review/confirm form |
| `App/MerchantPerkValidityCalendar.swift:94` | perk validity calendar editor | D | D | OK | calendar form, tall |
| `App/MerchantPersonalIncomeHandoff.swift:109` | personal income nav destination | C | D | MIGRATED | navigable content-heavy income pages |
| `App/MerchantPersonalIncomeHandoff.swift:266` | ledger personal assets nav | D | D | OK | navigable content-heavy pages |
| `App/MerchantRegistrationAvailabilityPicker.swift:69` | registration availability editor | D | D | OK | date form |
| `App/MerchantRegistrationAvailabilityPicker.swift:156` | same sheet's own detents | D | D | OK | date form |
| `App/MerchantReviewPhotoGallery.swift:186` | review photo gallery viewer | D | E | MIGRATED | photo viewer should be full-screen |
| `App/MerchantStationServiceTimeFields.swift:43` | station service time editor | D | D | OK | time form |
| `App/MerchantStationSubmissionImportView.swift:158` | station submission import sheet | D | D | OK | import form |
| `App/MerchantStoreFieldEntry.swift:44` | store field editor | D | D | OK | edit form |
| `App/MerchantStoreIndustryPicker.swift:49` | store industry picker | D | D | OK | list picker |
| `App/MerchantTeamDangerConfirm.swift:54` | remove member / revoke invite confirm | B | A | MIGRATED | irreversible destructive confirm |
| `App/MerchantTemplateAssistSheet.swift:95` | template suggestion edit | D | D | OK | edit form |
| `App/MerchantTemplateCategoryPicker.swift:65` | template category search+list | C | D | MIGRATED | search+list picker |
| `App/MessagingComponents.swift:481` | IM route picker, search+paged list | C | D | MIGRATED | search+list picker |
| `App/MessagingHistoryView.swift:1040` | peer member report form | C | D | MIGRATED | report form with reasons + detail |
| `App/MessagingHistoryView.swift:1300` | chat safety status + confirm | C | C | OK | short safety actions and confirm |
| `App/MistViews.swift:676` | mist riddles list | C (content sets medium+large) | C | OK | short in-game riddle list |
| `App/MistViews.swift:677` | mist atlas stats and finds | C (content sets medium+large) | D | OK — content already sets `.large` (MistViews.swift:571) | stats plus find lists scroll |
| `App/ModInstallationQaEditorView.swift:34` | QA review sheet | D | D | OK | review form |
| `App/ModInstallationTemplateEditorView.swift:151` | saved rehearsal view | D | D | OK | content-heavy |
| `App/ModInstallationTemplateEditorView.swift:192` | template edit review: all fields + confirm | C | D | MIGRATED | field list scrolls at medium |
| `App/ModInstallationView.swift:119` | template editor | D | D | OK | edit form |
| `App/ModInstallationView.swift:125` | QA editor | D | D | OK | edit form |
| `App/ModInstallationView.swift:127` | venue operations | D | D | OK | content-heavy form |
| `App/ModInstallationView.swift:132` | topic editor | D | D | OK | edit form |
| `App/ModInstallationView.swift:141` | install confirmation: hash facts + preview | C | D | MIGRATED | many facts and preview card scroll |
| `App/ModInstallationView.swift:150` | fact review: content, rules, graph | C | D | MIGRATED | long content review scrolls |
| `App/ModInstalledTextReadView.swift:41` | installed text reader | D | D | OK | text-heavy |
| `App/ModUpgradeView.swift:192` | buyer upgrade purchase confirm | B | A | MIGRATED | purchase confirmation |
| `App/ModVenueOperationsView.swift:281` | revoke version confirm | B | A | MIGRATED | irreversible destructive confirm |
| `App/ModVenueOperationsView.swift:331` | venue consent review form | C | D | MIGRATED | per-venue sections + attestation scroll |
| `App/MPGap/AccountPublish/AccountPublishGapViews.swift:257` | reject team applicant confirm | B | A | MIGRATED | irreversible destructive confirm |
| `App/MPGap/AccountPublish/ProjectEditThemeRulesSection.swift:95` | result card rules editor | D | D | OK | edit form |
| `App/MPGap/AccountPublish/ProjectEditThemeRulesSection.swift:100` | D20 rules editor | D | D | OK | edit form |
| `App/MPGap/AccountPublish/ProjectEditTopicKeysRow.swift:175` | topic keys list: add/rename/delete | C | D | MIGRATED | editable list scrolls |
| `App/MPGap/Club/ClubGapRemainingViews.swift:59` | club post reference picker list | C | D | MIGRATED | list picker >6 rows |
| `App/MPGap/Member/OrientScoreGapViews.swift:30` | orienteering score board rows | C | D | MIGRATED | ranked list >6 rows |
| `App/MPGap/Member/OrientScoreGapViews.swift:111` | score appeal/dispute form | C | D | MIGRATED | form |
| `App/MPGap/PlayerContent/SearchMapExplorerGapView.swift:167` | map place detail card | C | C | OK | one info card over live map |
| `App/MPGap/PlayerContent/SearchMapExplorerGapView.swift:191` | map place detail detents | C | C | OK | one info card over live map |
| `App/MPGap/PlayerContent/SearchMapExplorerGapView.swift:196` | all search results list | C | D | MIGRATED | results list >6 rows |
| `App/MPGap/PlayerContent/SearchMapExplorerGapView.swift:228` | all search results detents | C | D | MIGRATED | results list >6 rows |
| `App/MPGap/PlayRoam/ObjectCardCategoryAndRenameSheets.swift:72` | object category single-select list | C | C | OK | small picker |
| `App/MPGap/PlayRoam/ObjectCardCategoryAndRenameSheets.swift:147` | rename object, one text field | C (medium) | C | OK | one-line input |
| `App/MPGap/PlayRoam/PlayToolsAndLeadSheetView.swift:373` | play tools + preference toggles | C | C | OK | quick tools and toggles |
| `App/MPGap/PlayRoam/RoamSessionToolsSheetView.swift:77` | roam more tools, three rows | C | C | OK | short tool menu |
| `App/MPGap/XmasHunt/XmasHuntEntry.swift:268` | my Xmas cards collection | sheet (default=large, no detent) | D | OK | scrolling collection; implicit large, add explicit detent |
| `App/MPGap/XmasHunt/XmasHuntRewardViews.swift:48` | my Xmas cards collection | sheet (default=large, no detent) | D | OK | scrolling collection; implicit large, add explicit detent |
| `App/NativeAttributeAuthorProjectHost.swift:211` | attribute author project editor | D | D | OK | content-heavy editor |
| `App/NativeAttributeAuthorViews.swift:230` | leave with unsaved changes | B | B | OK | discard/keep choice on close |
| `App/NativeAttributeAuthorViews.swift:234` | confirm project action | B | B | OK | confirms action just started |
| `App/NativeAttributeAuthorViews.swift:426` | delete check, read references | B | B | OK | starts reference check, not final delete |
| `App/NativeBlacklistView.swift:200` | unblock review: person + confirm | C (medium) | C | OK | one card, one action |
| `App/NativeChannelManagementPermissionsView.swift:114` | permission change review confirm | C | C | OK | few fields plus confirm |
| `App/NativeChannelManagementViews.swift:206` | create channel editor | D | D | OK | form |
| `App/NativeChannelManagementViews.swift:466` | channel progress view | D | D | OK | content-heavy |
| `App/NativeChannelManagementViews.swift:473` | channel webhook management | D | D | OK | content-heavy |
| `App/NativeChannelManagementViews.swift:592` | channel settings review: all fields | C | D | MIGRATED | settings field list scrolls |
| `App/NativeChannelMessageActionSheet.swift:73` | edit message form | C | D | MIGRATED | compose/edit form |
| `App/NativeChannelMessageActionSheet.swift:95` | recall message with reason form | C | D | MIGRATED | form with reason and recovery |
| `App/NativeChannelMessageActionSheet.swift:99` | message revision history list | C | D | MIGRATED | paged list >6 rows |
| `App/NativeChannelMessageBubbleView.swift:80` | video message playback | D | E | MIGRATED | video viewer should be full-screen |
| `App/NativeChannelMessageConversationHost.swift:76` | image attachment preview | D | E | MIGRATED | photo viewer should be full-screen |
| `App/NativeChannelMessageConversationHost.swift:100` | voice message compose | D | D | OK | compose |
| `App/NativeChannelMessageConversationHost.swift:111` | file message compose | D | D | OK | compose |
| `App/NativeChannelMessageConversationHost.swift:122` | video message compose | D | D | OK | compose |
| `App/NativeChannelMessageConversationHost.swift:169` | group poll create | D | D | OK | compose form |
| `App/NativeChannelMessageEntry.swift:60` | pinned messages list | C | D | MIGRATED | list >6 rows |
| `App/NativeChannelMessageEntry.swift:64` | message search | D | D | OK | search+list |
| `App/NativeChannelReportRecoveryEntry.swift:115` | report recovery ticket detail | C | D | MIGRATED | ticket details |
| `App/NativeChannelReportSheet.swift:43` | channel report form | C | D | MIGRATED | report form |
| `App/NativeClubNotificationDefaultView.swift:155` | confirm shared default notification level | C | C | OK | one card plus confirm |
| `App/NativeConditionAuthorEntry.swift:112` | condition author project editor | D | D | OK | content-heavy editor |
| `App/NativeConditionAuthorView.swift:96` | discard unsaved condition edits on close | B | B | OK | discard/keep after close action |
| `App/NativeConditionAuthorView.swift:288` | condition field edit form | D | D | OK | form/compose belongs tall |
| `App/NativeConditionAuthorView.swift:291` | confirm replace condition operation | B | B | OK | destructive choice on action just started |
| `App/NativeEnrollmentView.swift:134` | key enrollment create/revoke review card | C | C | OK | short confirm card, few facts |
| `App/NativeFriendChannelSourceEntry.swift:180` | friend request confirm with message | C | C | OK | single info card plus confirm |
| `App/NativeFriendHomeView.swift:280` | add friend by ID input | C | C | OK | one-line input |
| `App/NativeFriendHomeView.swift:327` | friend action confirmation form | C | C | OK | short confirm card |
| `App/NativeGallery/NativeGalleryFixture.swift:468` | gallery demo: pre-start prep card | C | C | OK | one info card, two buttons |
| `App/NativeGallery/NativeGalleryFixture.swift:531` | gallery demo: discard changes confirm | B | B | OK | discard choice, destructive role |
| `App/NativeNavigationCompletionViews.swift:216` | object badge route preview | D | D | OK | content-heavy preview |
| `App/NativeR2/CityOrientation/CityOrientationHintSheet.swift:48` | in-play hint ladder | C | C | OK | short contextual hint content |
| `App/NativeR2/CityOrientation/CityOrientationPunchSheet.swift:87` | station sheet: header, task, arrival, scan | C | D | MIGRATED | station detail in ScrollView, scrolls at medium |
| `App/NativeR2/CityOrientation/CityOrientationPunchSheet.swift:117` | confirm submit answer for review | B | B | OK | confirm/cancel on just-started submit |
| `App/NativeR2/CityOrientation/CityOrientationPunchSheet.swift:814` | alternate start-mode choices | B | B | OK | few choices about start action |
| `App/NativeR2/CityOrientation/CityOrientationRunView.swift:104` | persistent run panel over map | C (peek/medium/large) | C | OK | Maps-style non-modal panel, peek detent |
| `App/NativeR2/CityOrientation/CityOrientationRunView.swift:106` | run panel detents peek/medium/large | C | C | OK | height/medium/large map panel |
| `App/NativeR2/CityOrientation/CityOrientationRunView.swift:746` | navigation app picker | B | B | OK | nav app picker is action sheet |
| `App/NativeR2/FreeExplore/NativeFreeExploreArrivalSheet.swift:76` | store arrival card with actions | C | C | OK | single arrival card plus CTA |
| `App/NativeR2/FreeExplore/NativeFreeExploreMapView.swift:60` | persistent store list panel over map | C (peek/medium/large) | C | OK | Maps-style panel with peek detent |
| `App/NativeR2/FreeExplore/NativeFreeExploreMapView.swift:279` | store panel detents peek/medium/large | C | C | OK | map panel detents, non-modal |
| `App/NativeR2/Games/NativeGameHintSheet.swift:78` | skip stage confirm | B | B | OK | destructive choice on skip action |
| `App/NativeR2/Games/NativeGameHintSheet.swift:91` | game hint panel | C | C | OK | short hint levels |
| `App/NativeR2/Games/NativeGameKitsB.swift:365` | blind taste eyes-closed screen | E | E | OK | in-game immersive |
| `App/NativeR2/MapHome/RoamMapHomePlaceCard.swift:161` | choose directions app | B | B | OK | nav app picker |
| `App/NativeR2/MapHome/RoamMapHomeView.swift:115` | map layers: 3 pickers, 2 links | C | C | OK | quick pickers fit half screen |
| `App/NativeR2/MapHome/RoamMapHomeView.swift:120` | start roam: ≤4 action rows | C | C | OK | few short actions |
| `App/NativeR2/Motion/CYSheet.swift:6` | doc comment for cySheet wrapper | n/a (comment) | n/a | OK | not a presentation site |
| `App/NativeR2/Motion/CYSheet.swift:7` | doc comment for cySheet wrapper | n/a (comment) | n/a | OK | not a presentation site |
| `App/NativeR2/Motion/CYSheet.swift:140` | generic cySheet wrapper (isPresented) | n/a (wrapper) | n/a | OK | infrastructure; type decided at call sites |
| `App/NativeR2/Motion/CYSheet.swift:141` | generic cyFullScreenCover wrapper (isPresented) | n/a (wrapper) | n/a | OK | infrastructure; type decided at call sites |
| `App/NativeR2/Motion/CYSheet.swift:155` | generic cySheet plain path (isPresented) | n/a (wrapper) | n/a | OK | infrastructure; type decided at call sites |
| `App/NativeR2/Motion/CYSheet.swift:156` | generic cover plain path (isPresented) | n/a (wrapper) | n/a | OK | infrastructure; type decided at call sites |
| `App/NativeR2/Motion/CYSheet.swift:179` | generic cySheet wrapper (item) | n/a (wrapper) | n/a | OK | infrastructure; type decided at call sites |
| `App/NativeR2/Motion/CYSheet.swift:180` | generic cover wrapper (item) | n/a (wrapper) | n/a | OK | infrastructure; type decided at call sites |
| `App/NativeR2/Motion/CYSheet.swift:193` | generic cySheet plain path (item) | n/a (wrapper) | n/a | OK | infrastructure; type decided at call sites |
| `App/NativeR2/Motion/CYSheet.swift:194` | generic cover plain path (item) | n/a (wrapper) | n/a | OK | infrastructure; type decided at call sites |
| `App/NativeR2/Motion/CYSheet.swift:200` | doc comment for cySheet(isPresented:) | n/a (comment) | n/a | OK | not a presentation site |
| `App/NativeR2/Motion/CYSheet.swift:209` | doc comment for cySheet(item:) | n/a (comment) | n/a | OK | not a presentation site |
| `App/NativeR2/Motion/CYSheet.swift:218` | doc comment for cyFullScreenCover(isPresented:) | n/a (comment) | n/a | OK | not a presentation site |
| `App/NativeR2/Motion/CYSheet.swift:227` | doc comment for cyFullScreenCover(item:) | n/a (comment) | n/a | OK | not a presentation site |
| `App/NativeR2/Motion/MotionR2Flows.swift:47` | permission primer welcome→detail | C→D (height, large) | C→D | OK | short welcome, expands to scrolling detail |
| `App/NativeR2/Motion/MotionR2Flows.swift:80` | primer detents fitted height + large | conditional C/D | C/D | OK | fitted welcome, large for detail step |
| `App/NativeR2/Motion/NativeR2RouteReplay.swift:90` | route replay result panel | C (peek/medium/large) | C | OK | non-modal result panel over map |
| `App/NativeR2/Motion/NativeR2RouteReplay.swift:259` | result detents peek/medium/large | C | C | OK | map panel detents |
| `App/NativeR2/Story/NR2StageResultSheet.swift:99` | stage done: score, stamp, unlock | C | C | OK | one compact result card |
| `App/NativeR2/Story/NR2StoryAudioTransport.swift:226` | story audio player controls | C | C | OK | quick player controls |
| `App/NativeStoryWalkingAuthorView.swift:111` | discard walking-author edits | B | B | OK | discard choice on exit |
| `App/NativeWebhookManagementEntry.swift:270` | webhook editors / confirmation / credential | conditional C (confirm) / D | C/D | OK | confirm short; editors are forms |
| `App/NativeZeroHPAuthorView.swift:26` | zero-HP author editor | D | D | OK | editor form |
| `App/NearbyTeamViews.swift:133` | team application review confirm | D | C | MIGRATED | short confirm; outer .large conflicts inner medium |
| `App/NearbyTeamViews.swift:341` | discovery: collapsed footer / place detail | conditional C (128pt) / D | C/D | OK | peek footer vs full place detail |
| `App/NearbyTeamViews.swift:887` | team review confirm form | C | C | OK | title, applicant, consequences, 2 buttons |
| `App/NonCashRewardViews.swift:174` | reward presentation hint text | D | C | MIGRATED | three short lines, fits half screen |
| `App/NPCQuickQuestionBar.swift:27` | replace draft with quick question | B | B | OK | replace choice on action just started |
| `App/OfficialActionViews.swift:318` | official invite accept/decline confirm | C | C | OK | short confirm card |
| `App/OrientScoreReviewSection.swift:142` | score appeal/dispute form with reason | C | D | MIGRATED | compose form with TextEditor |
| `App/OwnedOrderComposition.swift:17` | login sheet | D | D | OK | sign-in form |
| `App/OwnedOrderComposition.swift:65` | login sheet | D | D | OK | sign-in form |
| `App/OwnedTopicCoverAuthorView.swift:201` | cover selection confirm, ~9 fact rows | C | D | MIGRATED | long fact list scrolls at medium |
| `App/OwnerDraftBrowserView.swift:41` | login sheet | D | D | OK | sign-in form |
| `App/OwnMediaAudioPreviewView.swift:206` | private audio preview player | D | C | MIGRATED | play button, slider, two notes |
| `App/OwnMediaImagePreviewView.swift:153` | private image zoom preview | D | E | MIGRATED | photo viewer should be full-screen |
| `App/OwnMediaModelPreviewView.swift:199` | private 3D model preview form | D | D | OK | preview controls plus notes |
| `App/ParticipantManagementDetailView.swift:77` | participant edit form | D | D | OK | edit form |
| `App/PassMarketViews.swift:1102` | gift ready share card | C | C | OK | one card, one action |
| `App/PhoneCountryField.swift:84` | country code search picker | C | D | MIGRATED | search plus long country list |
| `App/PhoneCountryField.swift:98` | country picker detents medium/large | C | D | MIGRATED | search+list picker belongs tall |
| `App/PlatformConsumerSessionOwner.swift:122` | guest login sheet | D | D | OK | sign-in form |
| `App/PlatformConsumerViews.swift:65` | navigation app picker | B | B | OK | nav app picker |
| `App/PlayAdvancedView.swift:282` | photo source camera/library | B | B | OK | source choice for capture action |
| `App/PlayAreaPopupCloseSurfaces.swift:643` | my check-in code | C | C | OK | single code card |
| `App/PlayDirectorView.swift:134` | default ending fallback with reason field | C | D | MIGRATED | multi-line reason form, scrolls |
| `App/PlayerGapViews.swift:418` | team trail share consent | C | C | OK | one toggle plus confirm |
| `App/PlayerGapViews.swift:458` | consent sheet medium detent | C | C | OK | one toggle |
| `App/PlayerJourneyViews.swift:402` | participation detail | D | D | OK | activity detail |
| `App/PlayExperienceView.swift:301` | play tools and lead sheet | C | D | MIGRATED | many rows, toggles, evidence cards |
| `App/PlayExperienceView.swift:313` | AI guide journal and prompts | C (inner medium/large) | D | MIGRATED | growing list >6 rows |
| `App/PlayExperienceView.swift:359` | stage settlement narrative | C | D | MIGRATED | narrative content scrolls at medium |
| `App/PlayHUD.swift:393` | in-play quick actions hub | C | C | OK | stop summary plus quick actions |
| `App/PlayHUD.swift:405` | hub detents medium/large | C | C | OK | quick actions |
| `App/PlayInPlayTools.swift:550` | clue drawer list | C | D | MIGRATED | clue and evidence list >6 rows |
| `App/PlayInPlayTools.swift:746` | clue drawer detents medium/large | C | D | MIGRATED | list content belongs tall |
| `App/PlayInPlayTools.swift:928` | role card reveal | C (content-fit height) | C | OK | single card, fitted height |
| `App/PlayKitCameraPresentation.swift:93` | in-play camera overlay | D | E | MIGRATED | camera is immersive full-screen |
| `App/PlayKitG5KitSupport.swift:96` | destructive kit confirm | A | A | OK | destructive confirm, two buttons |
| `App/PlayKitSpatialRevealView.swift:58` | spatial/AR reveal surface | D | E | MIGRATED | immersive in-game surface |
| `App/PlaySceneWeather.swift:23` | weather events list | C (cySheet default) | C | OK | short events list |
| `App/PlayStoreDayMerchantView.swift:60` | confirm submit arrival proof | A | A | OK | submit confirm, cancel/confirm |
| `App/PlayStoreDayMerchantView.swift:85` | store data-sharing consent | A | A | OK | consent decision needed now |
| `App/PlayStoreDayMerchantView.swift:97` | revoke store consent | A | A | OK | destructive confirm |
| `App/PlayStoreDayMerchantView.swift:467` | more arrival methods | B | B | OK | ≤2 choices on action |
| `App/PlayStoreDayMerchantView.swift:475` | location purpose before arrive | A | A | OK | decision before locating |
| `App/PrivacyProtectionView.swift:179` | legal document viewer | D | D | OK | terms text |
| `App/ProfileFavoriteRemovalView.swift:94` | remove favorite confirm | C | C | OK | short preview plus destructive button |
| `App/ProfileFavoriteRemovalView.swift:190` | remove favorite (recovery) confirm | C | C | OK | short preview plus destructive button |
| `App/ProjectAlbumImageAuthorField.swift:33` | story image author | D | D | OK | edit/compose form |
| `App/ProjectAlbumPhotoRemovalButton.swift:69` | remove album photo confirm | D | C | MIGRATED | few rows plus one destructive button |
| `App/ProjectCategoryPicker.swift:136` | category multi-select list | C | D | MIGRATED | server list may exceed 6 |
| `App/ProjectChapterAudioField.swift:98` | clear chapter audio | B | B | OK | destructive choice on action |
| `App/ProjectChapterRemovalPresentation.swift:159` | remove chapters confirm | C | C | OK | warning, chapter list, destructive button |
| `App/ProjectCityStoryNodeRemovalController.swift:146` | remove city story nodes confirm | C | C | OK | warning, node names, destructive button |
| `App/ProjectDraftNodeOverview.swift:95` | draft node overview | D | D | OK | content-heavy overview |
| `App/ProjectDraftStoryPreviewView.swift:73` | draft story preview | D | D | OK | content-heavy preview |
| `App/ProjectEditDatePicker.swift:108` | graphical date-time picker | C | D | MIGRATED | graphical calendar plus rows scrolls at medium |
| `App/ProjectEditDetailForms.swift:244` | story image author | D | D | OK | edit form |
| `App/ProjectEditDetailForms.swift:250` | story audio upload author | C | D | MIGRATED | multi-section upload form |
| `App/ProjectEditDetailForms.swift:256` | story template chooser | D | D | OK | template list |
| `App/ProjectEditDetailForms.swift:464` | chapter video source: camera / library | B | B | OK | two source choices for action just started |
| `App/ProjectEditDetailForms.swift:737` | play choice: pick template / create new | B | B | OK | two choices for add action just started |
| `App/ProjectEditDetailForms.swift:777` | gallery layout picker, 4 options | C | C | OK | small picker ≤6 options |
| `App/ProjectEditDetailForms.swift:801` | speaker (cast) picker list | C | C | OK | small picker; large detent covers long casts |
| `App/ProjectEditOverviewKit.swift:156` | topic detail sheet (anchor) | D | D | OK | content-heavy topic details form |
| `App/ProjectEditOverviewKit.swift:278` | map node place peek card | C | C | OK | one info card over map, peek+medium |
| `App/ProjectEditPendingPresentation.swift:84` | pending node edit form | D | D | OK | full node edit form |
| `App/ProjectEditPreparedReview.swift:41` | prepared publish review | D | D | OK | review content list scrolls |
| `App/ProjectEditStarterPresentation.swift:16` | starter chapter / first-node editor | D | D | OK | chapter editor or node form |
| `App/ProjectEditView.swift:399` | theme look grid, 4 styles | C | C | OK | small picker of 4 styles |
| `App/ProjectEditView.swift:417` | cover image crop view | C | E | MIGRATED | image crop is immersive editing, needs full screen |
| `App/ProjectEditView.swift:622` | mode copy confirm / mode picker | C | C | OK | short confirm text or small picker |
| `App/ProjectEditView.swift:627` | publish submission result + evidence list | C | D | MIGRATED | result list with status and evidence sections scrolls |
| `App/ProjectEditView.swift:633` | owned topic cover author form | C | D | MIGRATED | multi-section form with fields and actions |
| `App/ProjectEditView.swift:639` | approved release preparation form | C | D | MIGRATED | hero header, summary, states, publication; scrolls |
| `App/ProjectEditView.swift:646` | approved topic review request form | C | D | MIGRATED | hero header form with review content; scrolls |
| `App/ProjectEditView.swift:2055` | topic detail page form | D | D | OK | content-heavy topic detail form |
| `App/ProjectEndingConditionPicker.swift:65` | ending condition editor | D | D | OK | condition form/picker |
| `App/ProjectEndingConditionPicker.swift:194` | story condition editor | D | D | OK | condition form/picker |
| `App/ProjectInitialStateEditor.swift:69` | initial state editor | D | D | OK | edit form |
| `App/ProjectMerchantDraftViews.swift:18` | merchant draft chooser panel | D | D | OK | merchant search/list picker |
| `App/ProjectNodeBusinessHoursField.swift:102` | business hours edit form | D | D | OK | edit form |
| `App/ProjectNodeDurationField.swift:73` | node duration edit form | D | D | OK | edit form |
| `App/ProjectNodeGameplayRemovalField.swift:55` | confirm remove node gameplay | B | A | MIGRATED | single irreversible destructive confirm belongs in alert |
| `App/ProjectNodeImageAuthorView.swift:116` | node image author/picker | D | D | OK | image authoring form |
| `App/ProjectNodeNarrativeFields.swift:151` | node narrative edit form | D | D | OK | compose/edit form with save |
| `App/ProjectNodePhotoRemovalField.swift:95` | confirm remove node photo | B | A | MIGRATED | single irreversible destructive confirm belongs in alert |
| `App/ProjectNodePlacePicker.swift:161` | node place search + results | C | D | MIGRATED | search+list picker scrolls at medium |
| `App/ProjectNodePlacePicker.swift:315` | map-center place picker | D | D | OK | map picker needs full height |
| `App/ProjectNodeRouteMappingEditor.swift:81` | route mapping stop chooser | D | D | OK | list picker of stops |
| `App/ProjectNodeTemplateCreationField.swift:119` | template creation host | D | D | OK | multi-field create form |
| `App/ProjectNodeTemplateCreationField.swift:188` | story-game template creation host | D | D | OK | multi-field create form |
| `App/ProjectNodeTemplateSelectionField.swift:45` | template selection list | D | D | OK | list picker >6 rows |
| `App/ProjectPendingNodeRemovalController.swift:178` | confirm remove pending nodes | C | A | KEPT (owner) — stateful confirm form (stale check, node list) | destructive confirm; node names fit alert message |
| `App/ProjectStoryFabuParity.swift:165` | place capture form | D | D | OK | place entry form |
| `App/ProjectStoryVariablePicker.swift:89` | story variable picker | D | D | OK | variable list picker |
| `App/ProjectTeamConfigurationEditor.swift:73` | team configuration editor | D | D | OK | edit form |
| `App/ProjectTicketMeetingPointFields.swift:107` | ticket meeting point editor | D | D | OK | edit form with place |
| `App/ProjectTopicMediaHost.swift:31` | topic cover/gallery media sheet | D | D | OK | media picking/upload flow |
| `App/PublishingManagementViews.swift:165` | confirm remove / online / offline | B | A | MIGRATED | one-action confirm incl. irreversible remove |
| `App/PublishingModesFixtureSupport.swift:21` | DEBUG fixture editor seed list | D | D | OK | debug fixture list |
| `App/PublishingModesViews.swift:650` | place / category / collaborator picker | C | D | MIGRATED | search+list pickers scroll at medium |
| `App/PublishingModesViews.swift:682` | activity publish local review summary | C | C | OK | short 5-row summary with confirm |
| `App/PublishingModesViews.swift:1398` | activity time range sheet | D | D | OK | date/time range form |
| `App/PublishTabRootView.swift:88` | login view | D | D | OK | sign-in form |
| `App/QuickPublishingJourneyOwner.swift:179` | AI draft or place picker | D | D | OK | compose / search+list picker |
| `App/RetainedPublicReviewImages.swift:29` | review photo viewer | D | E | MIGRATED | photo viewer should be full-screen cover |
| `App/RewardPledgeViews.swift:1433` | QR code scanner | D | E | MIGRATED | camera/QR scan is full-screen cover |
| `App/RoamExplorationExportView.swift:266` | system share sheet for export | C | C | OK | system share at medium/large |
| `App/RoamFinishReportView.swift:176` | stamp postcard printer | C | D | MIGRATED | tall postcard ScrollView scrolls at medium |
| `App/RoamLiveAddressSearch.swift:169` | nav app picker | B | B | OK | nav app picker for started action |
| `App/RoamLiveAddressSearch.swift:174` | address search sheet | D | D | OK | search+list picker |
| `App/RoamLiveSessionView.swift:283` | live session "more" details list | C | D | KEPT (owner) — map companion; code drives a medium/large detent selection | multi-section session list scrolls at medium |
| `App/RoamLiveSessionView.swift:284` | first discovery place card | C | C | OK | one place card + 3 options (half/full) |
| `App/RoamLiveSessionView.swift:287` | AI guide entries list | C | D | MIGRATED | growing list of guide lines scrolls |
| `App/RoamLiveSessionView.swift:288` | roam / mist how-to rules | C | D | MIGRATED | rules text belongs in tall sheet |
| `App/RoamLiveSessionView.swift:290` | roam / mist how-to rules detents | C | D | MIGRATED | rules text belongs in tall sheet |
| `App/RoamLiveSessionView.swift:293` | address search sheet | D | D | OK | search+list picker |
| `App/RoamLiveSessionView.swift:299` | roam tools menu, 3 rows | C | C | OK | short 3-row menu |
| `App/RoamLiveSessionView.swift:306` | location permission primer | D | E | MIGRATED | permission onboarding primer, explicit choice to close |
| `App/RoamLiveSessionView.swift:325` | check-in stamp sheet | D | C | MIGRATED | short stamp rows; outer large overrides inner medium |
| `App/RoamLiveSessionView.swift:326` | topic shop details sheet | D | D | OK | topic details content |
| `App/RoamLiveSessionView.swift:346` | session sheet detents with selection | C | D | KEPT (owner) — map companion; code drives a medium/large detent selection | heavy session list scrolls at medium |
| `App/RoamLiveSessionView.swift:2566` | paused history / settings / album | D | D | OK | content-heavy browse views |
| `App/RoamLiveSessionView.swift:2662` | check-in stamp rows | C | C | OK | short content; conflicts with outer large at :325 |
| `App/RoamLiveTopicSheet.swift:75` | live topic info details | C | D | MIGRATED | topic details are content-heavy; outer sets large |
| `App/RoamMedalShareView.swift:92` | system share sheet for medal | C | C | OK | system share at medium/large |
| `App/RoamPlayerExtrasViews.swift:62` | confirm revoke share link | A | A | OK | destructive confirm, two buttons |
| `App/SessionOfflineRetrySupport.swift:539` | flashlight offline recovery screen | D | E | MIGRATED | immersive full-screen offline recovery with gesture beam |
| `App/SessionOfflineRetrySupport.swift:546` | flashlight offline recovery detents | D | E | MIGRATED | immersive full-screen offline recovery with gesture beam |
| `App/ShopNPCQuestionReuseButton.swift:43` | replace current draft question? | B | B | OK | replace-draft choice for action just started |
| `App/SquareBrowserView.swift:851` | talent creator profile card | C | C | OK | one info card with follow |
| `App/SquareCloudFeedViews.swift:285` | post actions: favorite/edit/delete/report | C | B | MIGRATED | ≤4 post actions fit action sheet |
| `App/SquareDeletionViews.swift:88` | confirm delete post/comment | C | A | KEPT (owner) — stateful confirm form (busy progress) | irreversible destructive confirm belongs in alert |
| `App/TeamHomeView.swift:677` | team invite QR code | C | C | OK | one QR info card |
| `App/TeamReportReasonSheet.swift:85` | team report reason form | C | D | MIGRATED | report forms go in tall sheet per rule |
| `App/TemplateAdditionalSampleBrowserView.swift:143` | sample presentation view | D | D | OK | content-heavy sample preview |
| `App/TemplateAdoptionViews.swift:135` | choose node to bind place | B | D | MIGRATED | unbounded node list can exceed 6 rows |
| `App/TemplateAdoptionViews.swift:191` | confirm save as template | B | B | OK | single non-destructive choice for started action |
| `App/TemplateAuthoringMetadataSelectors.swift:157` | metadata field selector | D | D | OK | list picker with loading |
| `App/TemplateAuthoringMetadataSelectors.swift:331` | venue selector, 7 presets | D | D | OK | 7 options exceeds small picker |
| `App/TemplateAuthoringMineView.swift:254` | shelf add/remove/delete confirm | C | A | KEPT (owner) — stateful confirm form (async, DEBUG fixture) | one-action confirm incl. irreversible delete |
| `App/TemplateAuthoringPublishFlow.swift:79` | publish success result panel | D | C | MIGRATED | short success card; inner sets medium |
| `App/TemplateAuthoringPublishResultPresentation.swift:83` | publish success badge + text | C | C | OK | short result card; outer :79 sets large |
| `App/TemplateAuthoringSavedResultPresentation.swift:83` | saved success badge + text | C | C | OK | short result card; outer SaveFlow sets large |
| `App/TemplateAuthoringSaveFlow.swift:96` | saved success result panel | D | C | MIGRATED | short success card; inner sets medium |
| `App/TemplateAuthoringView.swift:1825` | participation mode picker, 3 options | C | C | OK | small picker ≤6 options |
| `App/TemplateAuthoringView.swift:1870` | venue preset list, 7 options | C | D | MIGRATED | 7 options exceeds small picker |
| `App/TemplateAuthoringView.swift:1956` | optional module editor (reward/story/…) | C | D | MIGRATED | module forms in ScrollView, content-heavy |
| `App/TemplateAuthoringView.swift:2058` | category multi-select list | C | D | MIGRATED | unbounded loaded category list scrolls |
| `App/TemplateExternalGameImportSheet.swift:96` | QR code scanner | D | E | MIGRATED | camera/QR scan is full-screen cover |
| `App/TemplateMediaReviewPanel.swift:75` | template media review panel | D | D | OK | review list content |
| `App/TemplateOptionalModuleManager.swift:198` | optional modules review list | D | D | OK | review list |
| `App/TopicLocationTodosSection.swift:66` | location to-dos sheet | D | D | OK | to-do list with bindings |
| `App/TopicLocationTodosSection.swift:131` | choose stop list | D | D | OK | list picker of nodes |
| `App/UsageConsentGateView.swift:81` | legal document viewer | D | D | OK | terms text |
| `App/UsageConsentGateView.swift:231` | launch usage consent gate | C | D | MIGRATED | terms/consent text with bullets belongs in tall sheet |
| `App/UsageConsentGateView.swift:265` | sign-in usage consent gate | C | D | MIGRATED | terms/consent text with bullets belongs in tall sheet |
| `App/WalkingNavigationView.swift:71` | walking route details + steps | conditional: C, D at AX sizes | D | MIGRATED | step list >6 rows scrolls at medium |
| `App/WelcomeView.swift:73` | "Mine" usage consent gate | C | D | MIGRATED | terms/consent text with bullets belongs in tall sheet |
| `App/WithdrawalHistoryView.swift:260` | withdrawal record detail | C | C | OK | one info card |
| `App/WorkshopCommerceView.swift:228` | purchase confirmation with terms | D | D | OK | terms facts too rich for alert |
| `App/WorkshopPaidInstallView.swift:42` | paid install flow | D | D | OK | multistep content-heavy sheet |
| `App/WorkshopPaidProfessionalView.swift:28` | paid professional generation view | D | D | OK | content-heavy form |
| `App/WorkshopPaidProfessionalView.swift:103` | generated detail sheet | D | D | OK | detail content |
| `App/WorkshopPurchasedUpgradeEntry.swift:196` | mod upgrade draft sheet | D | D | OK | compare/edit form |


## App/ — sites found while migrating (not in the original list)

| Where | What | Current → Target | Status |
|---|---|---|---|
| `App/DesignSystem/CYDSDialogSheet.swift` `cyDialogSheet` (79 uses in 54 files) | G11 drew every `.alert` / `.confirmationDialog` as a bottom sheet | C → A / B | MIGRATED — the modifier now presents the system `.alert`; the 12 uses that offer 2+ choices call `.confirmationDialog` directly; 5 info-only uses are `cyToast` |
| `App/DesignSystem/CYConfirmSheet.swift` (9 callers) | confirm sheets | C → A | MIGRATED via `cyConfirmAlert` (design fixtures still show the sheet) |
| `App/MemberAreaPopupSurfaces.swift` `MemberConfirmSheet` (6 callers) | confirm sheets | C → A | MIGRATED via `memberConfirmAlert`; `MessagingHistoryView.swift:1327` stays (stateful safety form) |
| `CYOptionSheet` / `MemberOptionSheet` (3 direct callers) | option lists in sheets | C → B | MIGRATED via `cyOptionSheetDialog`; wrapper views used only by fixtures are unchanged |
| QR scanners (7: Merchant game node, verification, app root, club quick actions, free explore, player parity, city orientation punch) | camera in a sheet | D → E | MIGRATED to `cyFullScreenCover` |
| `CheinUI/Sources/L12Passes/MarketScreen.swift` gift menu | custom menu layer | custom → B | MIGRATED to `cheinActions` |
