# ui-2 · native behaviour of clubs, teams, projects, publishing (12-24)

Branch `ui/std-native-1224`, base `ui/batch-1222-b28`. Read from code only, on the live path (the provider registered
through `CheinData`); nothing was compiled or run. Line numbers point at the code **before** the repair (base
`5d1a66f01`); the commit named in a note repairs it.

The seven points: 1 system back and edge swipe (取消 on a full-screen task, asking only when something would be lost) ·
2 sheets (detents, drag indicator, close where the kit puts it, scrolls at large text) · 3 Dynamic Type AX5 ·
4 VoiceOver · 5 haptics through `cheinHaptic` · 6 keyboard · 7 pull to refresh that reads the server again without
hiding what is shown (and no `.task` on a view that starts empty: none found in these pages).

Cells: pass · fixed · **fail** (open, with the reason) · n/a.

**Counts: 130 pass · 63 fixed · 8 fail · 44 n/a (35 pages × 7).** The 8 fails are L10 only (`L10Scaffold`'s system bar, `MyTeamsView`), handed to another agent on top of this branch.

Commits: `a90c624` projects · `a469919` teams · `0bee29c` clubs · `21cc6de` publishing · after the review of 12-24: `965a664` + `52ffbf2` approved look kept (back arrow on 加入码, no ✕ added to `<h4>` sheets), `0bcbbc8` points 2-5 · after the review of `33c89f8`: `1b56caa` (tab kept, refresh on the page's own scroll view, L17 close leading, leaving asks, AX5 card and wheel).

How the refreshes work: every pull calls a `quiet` read and never switches to the loading skeleton.
- A connection or server failure while something is shown keeps it and says **刷新失败，请重试 / "Couldn't refresh.
  Try again"**: one text on every page (`L08Refresh`, `L17Refresh`, `L18Refresh`, team-detail).
- A refusal changes the page as the first read does, through the lane's existing mapping: signed out, no
  permission, gone, not open (`L08LiveFail` codes; L17 `signed out`; L10 `team.signIn` and `.empty`; L18 the merchant
  gate and `.empty`).
- The silent re-read when a page comes back (`TeamDetailLiveView.reload`) stays silent.
- Every `.refreshable` sits on the page's own scroll view, inside its sheet modifiers, so no sheet inherits it:
  `L08Scaffold` / `L08RsPage` / `L17Screen` take a `refresh` closure, `ClubDetailPage(onRefresh:)` puts it on its
  `List`. It is there for the page's whole life: the closure depends only on the provider, never on page state. The
  template list sits in the editor's live branch, which does not change while the page is open.
- The first read is unchanged.



### 1 · Clubs (`L08Clubs`)

| page | 1 back | 2 sheets | 3 AX5 | 4 VoiceOver | 5 haptics | 6 keyboard | 7 refresh |
|---|---|---|---|---|---|---|---|
| club-detail (live `L08LiveClubDetail`) | pass | fixed | fixed | pass | pass | fixed | fixed |
| club-event | fixed | pass | fixed | pass | pass | pass | fixed |
| club-calendar | pass | pass | pass | pass | fixed | n/a | fixed |
| club-mine | pass | n/a | pass | fixed | pass | n/a | fixed |
| club-members | pass | n/a | fixed | fixed | pass | pass | fixed |
| club-create | pass | fixed | pass | pass | pass | pass | n/a |
| club-edit (live `L08LiveClubEdit`) | pass | fixed | fixed | pass | pass | pass | n/a |
| club-apply | fixed | n/a | pass | pass | pass | pass | n/a |
| club-enroll | pass | pass | fixed | fixed | pass | pass | fixed |
| club-join-requests | pass | pass | fixed | pass | pass | pass | fixed |
| club-roles | pass | pass | pass | fixed | pass | fixed | fixed |
| club-group-code | pass | n/a | pass | pass | pass | n/a | fixed |
| club-notify | pass | n/a | pass | pass | pass | fixed | n/a |
| club-transfer | pass | n/a | pass | pass | pass | n/a | n/a |
| club-badges | pass | fixed | pass | pass | pass | pass | fixed |

- **club-detail**: 2: `ClubDetail.swift:4351` 频道管理 sheet without drag indicator; `:4301` apply / welcome-note / edit-post sheets lost typed text on swipe (no guard) → kit `cheinDirtyGuard` on the sheet stack (0bee29c); the welcome-note sheet keeps no ✕: the approved sheet starts with its own `<h4>` title, which the prototype kit closes by the grabber (the ✕ added in 3476edb was taken out in 965a664); 3: `ClubDetail.swift:1498` event card `.frame(height:)` + `.clipped()` cut title/address → `minHeight`, picture no longer sets the height (0bee29c); 6: `ClubDetail.swift:2697` sheet scroll view did not close the keyboard → `.scrollDismissesKeyboard` on the sheet host `:4301` (the line itself is next to #1034) (0bee29c); 7: no `.refreshable`; `L08LiveClubs.swift:217` set `loading` on every read → quiet reload; a connection or server failure keeps the club and says 刷新失败，请重试, a refusal changes the page (0bee29c, 0bcbbc8). The pull sits on the page's own `List` (`ClubDetailPage(onRefresh:)`), so no sheet inherits it, and the open tab is kept across the rebuild for the same role (`L08LiveClubDetail.keptTab`) (1b56caa)
- **club-event**: 1: `L08MeetupPages.swift:71` Close drawn next to the system back on a pushed event → only for the card / lane root (0bee29c); 3: `ClubArrivalViews.swift:419` arrival card `.frame(height: 262)` with title and place overlaid → the text sets the height over a `minHeight` of 262, picture and gradient behind it; normal size unchanged (1b56caa); 7: no `.refreshable` → `load(quiet:)` keeps the event on a failed read (0bee29c). Pull works where the card scrolls (arrival, large text); the invite does not scroll at default size by owner rule (`L08MeetupPages.swift:11-14`)
- **club-calendar**: 5: `ClubDatesViews.swift:343` direct `.sensoryFeedback` → `cheinHaptic` (0bee29c); 7: `L08MeetupPages.swift:661` pull kept the calendar on a failed read but said nothing → 刷新失败，请重试 (1b56caa)
- **club-mine**: 4: `ClubRest.swift:742` row label was the name only (members, policy, 主理人 lost) → combined element, chevron hidden (0bee29c); 7: no `.refreshable`; `ClubRest.swift:551` blanked → quiet reload (0bee29c)
- **club-members**: 3: `ClubRest.swift:290` + `:395` `.fixedSize()` manage buttons squeezed the name → stack at AX sizes (0bee29c); 4: `ClubRest.swift:341` identity label dropped role and meta → `accessibilityValue` (0bee29c); 7: no `.refreshable`; `ClubRest.swift:63` blanked → quiet reload (0bee29c), on the page's own list so the report sheet does not inherit it (1b56caa)
- **club-create**: 2: `ClubForms.swift:2374` image sheet could not scroll → `L08DragSheet(scrolls:)` + `cheinSheetBody` (0bee29c); no ✕ is added: the approved sheet starts with `<h4>` and closes by the grabber (52ffbf2). 7: n/a, a form
- **club-edit**: 2: `ClubForms.swift:3472/3505/3537` image / type / prefs sheets: lists cut at AX5 → `L08DragSheet(scrolls:)` (0bee29c); no ✕ added, as club-create (52ffbf2); 3: `ClubForms.swift:3179` quota row title + count + stepper in one capsule → title on its own line at AX sizes (0bee29c). 7: n/a, a form
- **club-apply**: 1: `ClubForms.swift:1682` leaving from 介绍 after filling the form dropped the fields without asking → 放弃修改？ (放弃 / 继续编辑) once the fields differ from how the page opened; an untouched form leaves at once with the system back and the swipe (1b56caa). Step back inside the form stays the form's own back (`:1274`)
- **club-enroll**: 3: `ClubRest.swift:1508` 91 pt picture beside the name → picture over the name at AX sizes (0bee29c); 4: `ClubRest.swift:1526` label was 展开… only → name, date and sign-ups read, the action is the hint (0bee29c); 7: no `.refreshable`; `ClubRest.swift:1694` blanked → quiet reload (0bee29c); clear of #1061's `:1458`
- **club-join-requests**: 3: `ClubRest.swift:2058` `.fixedSize()` 拒绝/通过 column squeezed name and note → row under the text at AX sizes (0bee29c); 7: no `.refreshable`; `ClubRest.swift:1823` blanked → quiet reload (0bee29c). 2 note: the optional reject note sheet (`:1965`) is not guarded
- **club-roles**: 4: `L08OpPages.swift:477/515` picker rows without `.isSelected`; `:440` search glass read → fixed (0bee29c); 6: `Chrome.swift:175` `L08Scaffold` scroll view did not close the keyboard → `.scrollDismissesKeyboard` (0bee29c); 7: no `.refreshable` (`L08OpPages.swift:77`) → quiet reload (0bee29c)
- **club-group-code**: 7: no `.refreshable` → a new code while the old stays; a failed pull keeps a code that still has seconds left and says so, a refusal changes the page (`liveIssue(pulled:)`); or 选择场次 read again without opening the only session (0bee29c, 0bcbbc8)
- **club-notify**: 6: `L08OpPages.swift:1239/1256` field and editor had no way to close the keyboard → scaffold `.scrollDismissesKeyboard` (0bee29c). 7: n/a, compose
- **club-transfer**: 7: n/a, sample only (the live way goes to club-governance, another lane)
- **club-badges**: 2: `ClubRest.swift:914` create sheet lost name and description on swipe → `cheinDirtyGuard` (0bee29c); 7: no `.refreshable` (`ClubRest.swift:793`) → reload keeps the board on a failed read (0bee29c)

### 2 · Teams (`L10Teams`)

| page | 1 back | 2 sheets | 3 AX5 | 4 VoiceOver | 5 haptics | 6 keyboard | 7 refresh |
|---|---|---|---|---|---|---|---|
| my-teams (`MyTeamsView`, other agent: table only) | **fail** | pass | **fail** | pass | pass | n/a | **fail** |
| team-join (`MyTeamsView` + 加入码 sheet) | **fail** | pass | **fail** | pass | pass | fixed | **fail** |
| team-detail (live `TeamDetailLiveView`) | **fail** | fixed | fixed | pass | pass | n/a | fixed |
| team-create (live `TeamCreateLiveView`) | **fail** | pass | pass | pass | pass | n/a | n/a |
| pickup-teams | pass | pass | pass | pass | pass | pass | pass |
| club-topic-detail | n/a | n/a | n/a | n/a | n/a | n/a | n/a |

- **my-teams**: 1: `Support.swift:1014` `L10Scaffold` hides the system bar and draws `CheinBackButton` (`:1029`); the edge swipe is back through `cheinSystemSwipeBack` (`:1016`). Shared by every L10 page incl. `MyTeamsView.swift:481`, so left for the agent on MyTeamsView; 3: `MyTeamsView.swift:533` 4-tile stats row; `:920/:932` 进入队伍 overlay covers the member line; rows `:842/:901/:968` squeeze beside `L10DotWord` (`L10InviteSend.swift:853`). Received-invite row subtitle repaired in a469919 (`L10ReceivedInvite.swift:115`); 7: no `.refreshable`; `MyTeamsView.swift:366` blanks. Also `:168` `.task { liveStart() }` reruns on every return: the invite sheet reopens and the list blanks. Not edited (other agent)
- **team-join**: 1, 3, 7 as my-teams. 3: invite stamp `L10ReceivedInvite.swift:312` `.frame(height: 125)` → `minHeight` (a469919); 6: `L10ReceivedInvite.swift:529` join-code sheet scroll did not close the keyboard → fixed (a469919)
- **team-detail**: 1: `L10Scaffold` as my-teams; 2: `TeamLiveViews.swift:457` code sheet could not scroll → scrolls when it outgrows the sheet (a469919); 3: `TeamLiveViews.swift:702` applicant 拒绝/同意 beside the name; `L10TeamDetailParts.swift:340/347` leave bar `lineLimit(1)` cut 退出并移交队长 → stack at AX sizes (a469919). 3-column stats `L10TeamDetailParts.swift:131` is cramped, open (minor); 7: no `.refreshable`; `TeamLiveViews.swift:634` blanked on every return → pull reads the team and applicants, a return keeps the team (a469919); the pull sits on `L10Scaffold` inside the dialog and code-sheet overlays (1b56caa). The preview `TeamDetailView` (`missing-param` only) is the other agent's
- **team-create**: 1: `L10Scaffold` as my-teams. 3 note: `TeamCreateView.swift:573` locked field capsule crowds its ends at AX5 (minor). 6: the live page has no field. 7: n/a, a form
- **pickup-teams**: 1: the 加入码 cover keeps its back arrow (`L10PickupTeams.swift:443`): the approved page draws back, big line, six cells (`zzz-pickup-teams.js:177`). The 取消 of a469919 was taken out in 52ffbf2. 7: already `:117`
- **club-topic-detail**: Live goes to `topic-detail` of another lane (`Catalog.swift:192`); `TopicDetailView` is preview only. Notes for it: sheets `TopicDetailView.swift:1924` not guarded, editors `:855/:1036` no keyboard dismissal

### 3 · Projects (`L17Topics`)

| page | 1 back | 2 sheets | 3 AX5 | 4 VoiceOver | 5 haptics | 6 keyboard | 7 refresh |
|---|---|---|---|---|---|---|---|
| my-projects | pass | fixed | fixed | pass | pass | n/a | pass |
| project-detail | pass | fixed | fixed | pass | pass | n/a | fixed |
| earnings | pass | pass | fixed | fixed | pass | n/a | fixed |
| income-detail | pass | n/a | fixed | pass | pass | n/a | fixed |
| earnings-analysis | pass | n/a | fixed | pass | pass | n/a | fixed |

- **my-projects**: 2: review-history sheet `ProjectsFidSheets.swift:188`: `L17SheetHeader` drew ✕ trailing (`Chrome.swift:723`) plus a 关闭 button `:211` → ✕ leading for every L17 sheet (owner decision 12-24, as the approved `tt-gx`), the extra 关闭 goes (the approved sheet draws none) (1b56caa); half height, drags to large (`Session.swift:118`, a90c624); 3: `EarningsFidKit.swift:204` segment labels `lineLimit(1)` cut 模板/Templates → two lines at AX sizes; `Projects.swift:812` review comment `lineLimit(2)` → unlimited at AX (a90c624)
- **project-detail**: 2: as my-projects (same sheet, 1b56caa); 3: `Projects.swift:1408` status banner action beside the text → under it at AX sizes (a90c624); 7: no `.refreshable`; `load()` (`Projects.swift:1128`) never read the server again once cached → pull reads the tab again, a failed read keeps the page (a90c624); clear of #1061's lines
- **earnings**: 3: `EarningsFidKit.swift:403` ledger amount `.fixedSize()` beside the title; `:500` chart month label `lineLimit(1)`; `Earnings.swift:151` four round actions wrapped letter by letter → stack at AX sizes (a90c624); 4: `Earnings.swift:306` inert 可提现 row read as a button → trait removed (a90c624); 7: no `.refreshable`; `Earnings.swift:71` `live = .loading` → `refresh()` without the skeleton (a90c624); the picked bar is kept by its month (0bcbbc8); on `L17Screen`'s own scroll view (1b56caa)
- **income-detail**: 3: segment and ledger rows as earnings (a90c624); 7: no `.refreshable`; `Earnings.swift:477-480` cleared the rows → page 1 again with the rows shown (a90c624)
- **earnings-analysis**: 3: `Earnings.swift:934` source rows label + amount, `EarningsFidKit.swift:500` chart label → stack at AX sizes (a90c624); 7: no `.refreshable`; `Earnings.swift:841` `live = .loading` → quiet refresh (a90c624); both picked bars kept by month (0bcbbc8)

### 4 · Publishing (`L18Publish`)

| page | 1 back | 2 sheets | 3 AX5 | 4 VoiceOver | 5 haptics | 6 keyboard | 7 refresh |
|---|---|---|---|---|---|---|---|
| publish-topic | pass | pass | fixed | pass | pass | pass | fixed |
| project-edit | pass | pass | fixed | pass | pass | pass | fixed |
| publish-map | pass | n/a | pass | pass | pass | n/a | n/a |
| publish-template | pass | n/a | pass | pass | pass | n/a | n/a |
| template-editor | pass | fixed | pass | fixed | pass | fixed | n/a |
| publish-activity | pass | fixed | fixed | pass | pass | fixed | n/a |
| topic-pricing-partner | pass | pass | fixed | fixed | pass | n/a | fixed |
| topic-merchant-info | pass | fixed | fixed | pass | pass | n/a | fixed |
| topic-merchant-apply | fixed | pass | pass | pass | pass | pass | n/a |

- **publish-topic**: 3: `TopicEditorScreen.swift:2083` preview `.frame(height: 180)` → `minHeight`, picture no longer sets it; `:1878` sheet titles `lineLimit(1)` → two lines at AX; `:1347` bottom bar pills → stack at AX (21cc6de); 7: template list `:3012` had no `.refreshable` → reads again with the rows shown (21cc6de); clear of #1061's lines. 1: 取消 asks only with edits (`:522`, `:551-562`)
- **project-edit**: Same screen as publish-topic, same repairs (21cc6de)
- **publish-map**: 1 note: `PublishMapScreen.swift:211` draws a glass back only when the map is the first page of its stack (no bar over the map); pushed from the editor it has the system back. 7: n/a, reads the editor's draft
- **publish-template**: No list or record read (signed-in check only)
- **template-editor**: 2: `Chrome.swift:397` `L18SheetHeader` ✕ trailing → leading (21cc6de); 4: `TemplateEditorScreen.swift:2791` correct-answer toggle without `.isSelected` → fixed (21cc6de); 6: `TemplateEditorScreen.swift:3028` player preview (answer, decimal-pad guess) had no way to close the keyboard → scroll closes it (21cc6de). 7: n/a, editor; template loading is another agent's
- **publish-activity**: 2: `L18SheetHeader` as template-editor (21cc6de); 3: time wheel `PublishActivityScreen.swift:2287-2289` fixed row height → grows with the text (`@ScaledMetric`, never below the design's 44 pt); time cards `:1192` → stack at AX sizes (1b56caa); 6: place search `:1045` and partner sheet `:1417` → scroll closes the keyboard (21cc6de). Clear of #1061's `:210-213/879/907`
- **topic-pricing-partner**: 3: `TopicPricingKit.swift:823` key/value row squeezed long values → value under the key at AX (21cc6de); 4: same rows were separate elements (`TopicPricingScreen.swift:691-699`) → combined (21cc6de); 7: no `.refreshable`; `TopicPricingScreen.swift:812` blanked → quiet reload (21cc6de)
- **topic-merchant-info**: 2: `TopicMerchantScreen.swift:913` sheets could not scroll → scroll at large text (21cc6de); 3: `TopicMerchantScreen.swift:405` four round actions → stack at AX (21cc6de); 7: no `.refreshable`; `:1162` blanked → quiet reload on the live page only (21cc6de)
- **topic-merchant-apply**: 1: back (`TopicMerchantApplyScreen.swift:1170`) and the swipe dropped photos and notes without asking → while the form differs from how it opened, the system back gives way to one that asks 放弃修改？ (放弃 / 继续编辑) and the swipe is off; untouched, the system back and the swipe stay (1b56caa). 6: number pad `:392`, scroll closes it `:400`

## Choices kept by id (review point 5)

Checked on every page of this branch where something is chosen while the list can be read again:
- **角色** (`L08OpPages.swift`): member by `memberID` (`person.id`), role by its code (`item.0`). The pre-filled name
  is matched once, then the id is kept.
- **选择场次** (club-group-code): a tap opens the session at once, so nothing is kept between reads.
- **Partner lists**: publish-activity collaborators by `person.id` (`collabs`). The undo index is only where the
  row goes back. The pricing / merchant partner pages have no picker.
- **我的模板** (topic editor): picks by `templateID` (`L18TopicTemplates.chosenIDs`, `applyTemplateAnswer` checks each
  id against the whole list).
- **入会申请**: the reject sheet holds the row with its id (`rejecting = row`), and the write goes by `row.id`.
  Leaving rows are keyed by id (`leaving[row.id]`).
- **Team-detail applicants**: by id (`handling`, `unconfirmed`, `confirmReject`). **Club-enroll** open teams: by
  team id (`open`).
- **Earnings / analysis chart**: the picked bar was a position in the six months. After a refresh that starts a
  new month it would point at another month, so it is now kept by its `yyyy-MM` (`0bcbbc8`).

## Kit gaps (`CheinDesign`, not changed here)

- A sheet header with the close at `.cancellationAction` exists only as `cheinSheetBar`, which needs a navigation
  container. L17's sheet host (`L17HostLevel`, `Chrome.swift:494`) puts its sheets in a bare `ScrollView`, so
  `L17SheetHeader` keeps drawing its own round ✕, now at the leading edge. A kit header row for sheets without a
  `NavigationStack` (leading close, title, optional confirm) would let L17 and L18 use one component.
- Nothing else: haptics, sheets and the dirty guard were all available.

## What only a phone can tell

- **The team share overlay.** `L10Scaffold` draws its share sheet inside itself (`Support.swift`, not mine), so on
  team-detail that overlay sits inside the pull. Check that a pull inside it does nothing odd.
- **The badge create sheet.** It carries both the kit guard and its own `interactiveDismissDisabled(creating ||
  granting != nil)`. Check that a typed name blocks the swipe and asks.
- **AX5 layouts.** Every "stack at accessibility sizes" repair (L17 ledger, chart key and actions; L10 applicant row
  and leave bar; L08 members, join requests, enroll and quota rows; L18 key/values, bottom bar and quick actions)
  keeps the normal-size layout; check how the stacked one looks.
- **The look at normal size.** The repairs are meant to change behaviour only (owner, 12-24): a side-by-side of the
  `Pictures` pages against their approved halves shows whether one slipped.
- **Club-detail after a pull.** The page is rebuilt with the new data (`revision`): the open tab is kept and the list
  starts at the top.
- **Leaving a filled form.** club-apply and topic-merchant-apply: the back asks 放弃修改？ and the swipe is off only
  while something was entered.
- **Keyboard cover.** Fields are never covered only if the system safe area does its job inside these scroll views.
  Nothing pins a field to the bottom, but only a phone shows it.
- **VoiceOver reading order** of the newly combined rows: club row, member row, enroll row, key/value rows.

## Collisions and other work

- **#1034, #1061, #1058, #1078**: all are in the base merged at the end; merged clean. `cheinHaptic(...)` is kept
  where #1058 touched the same line.
- **#1061's lines**: no edit on them (`ClubDetail.swift` 236-255, 1588, 1911; `ClubRest.swift:1458`; `Projects.swift`
  1227-1240, 1782-1790, 1850-1890; `PublishActivityScreen.swift` 210-213, 879, 907; `TemplateEditorScreen.swift:1143`;
  `TopicEditorScreen.swift` 1308-1312, 1480, 2942-2960, 4111).
- **`MyTeamsView.swift`, `TeamDetailView.swift`**: no edits; their points are table only. `L10Scaffold`
  (`Support.swift:1014`) is shared with them, so the system bar for pushed L10 pages is left to that agent.
- **`TemplateEditorScreen`** template loading: not touched.

## Checks (Linux job of `cheinui-compile.yml`, on the merged head)

All pass except `check_expect_traps`. It fails on
`CheinUI/Tests/L02DiscoverTests/L02SavedPagingTests.swift:117,126`, which this branch does not touch. It fails the
same way on the base `ui/batch-1222-b28` (from #1052, the discover lane). The native-rules, default-styling and
plain-picture ratchets pass; no count went up.
