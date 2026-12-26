# QA-1226 A: buttons, timers and loads that never run

Branch `qa/1226-dead-triggers`, cut from `origin/ui/batch-1222-b32` at `a38d51e5a` (the merge of #1305). All line numbers
are for that commit. I found everything here by reading the code. I did not run the app (no device or simulator on this
runner), so each finding traces the live wiring from the route to the trigger.

## Refresh on batch 34 (2026-12-26, `c2c59fb381`)

**Repaired:** F25, F28, F34 (`7081b8a7f2`, #1454) and F27, F33 (`d2549d7071`, #1326). Their lines left `KNOWN_OPEN`.
**F29 was repaired and then broken again**: see F41 in [`qa-1226-dead-triggers-2.md`](qa-1226-dead-triggers-2.md).
The other 33 findings are **open**: the check still finds each of them. Their severities are the ones of the second
report.

## How these faults work (the QA-520 rule)

In QA-520 (repaired in #1305, commit `532bfd25f`), the start button was published from `kickerSection.onAppear` /
`.onChange(…, initial: true)`. A stop without a kicker line has an empty `kickerSection`. SwiftUI never runs a modifier on
a view that has no content, so the button was never published. The same holds for a `Group`, for a `Section` whose
content and header are both conditional, for an `if` without `else`, and for a `switch` case that draws `EmptyView()`.
The code already says this in several places: `PlayerParityBViews.swift:160` ("A lifecycle modifier on an empty group never
fires"), `TemplateAdoptionViews.swift:71` and `ClubOperationsViews.swift:1304`.

Most findings below are the **load-to-show** form of the fault:

```swift
@State private var card: Card?            // nil until the read answers
Group { if let card { CardView(card) } }  // empty while card == nil
    .task { card = await load() }         // never runs, so card stays nil: nothing ever appears
```

**Smallest general repair:** give the host a view that is always there in its first state, such as a skeleton or
progress row in the idle / nil branch (as P42 did in `PlayerParityBViews.swift`). The other way is to move the `.task` /
`.onChange` onto a parent that is always shown, as #1305 did. A finding is closed once the `.task` runs in the first
state.

## Findings (39), ordered by severity

P1 = the page or flow cannot be used, or data is lost. P2 = wrong, but there is a way round. P3 = minor.

### P1

**F1. Club manage tab: the 扫码 (scan) tile does nothing. A scan auto-started from a link never opens.** (ui-2, clubs)
- `App/ClubDetailQuickActions.swift:39`: `ClubManageQuickActions.body`, a `Group { if showsRows, … }`, holds
  `.task` (auto scan), `.onChange(of: scanRequest)` and `.cyFullScreenCover(isPresented: $scanning)`.
- Live wiring: `App/ClubDetailView.swift:385-390` mounts it as `.background { ClubManageQuickActions(… showsRows: false,
  scanRequest: $workbenchScanRequest …) }`. With `showsRows: false` the Group is always empty. The tile at
  `ClubDetailView.swift:511-512` sets `workbenchScanRequest = true`, and no `onChange` is there to read it.
- What the player sees: an owner or organiser taps 扫码 on the 管理 tab and nothing happens. The `autoScan` entry does
  nothing either.
- Repair: put the scan modifiers on a view that is always there, for example `Color.clear` inside that `.background`,
  or a `ViewModifier` applied to `workbenchQuickGrid`. The rows can stay where they are.

**F2. Club creation wizard: after one name error, step 3 (名称) stays stuck.** (ui-2, clubs)
- `App/ClubOperationsViews.swift:1349-1388`: the bottom `Section { if createBar == nil { … } }` holds `.onChange(of:
  draft.name)`, which clears `createNameError`. It also holds `onChange(createNameFocused)` (the name check when the field
  loses focus), `onChange(createNameTaken)`, `onChange(createStep / createChecking)` → `publishCreateBar()`, and
  `onDisappear`.
- The live create flow is stepped (`ClubPlayerSurface.flatCreateForm` is true only under `--uitesting-club-operations`).
  In that flow `createBar` is non-nil (`ClubOperationsViews.swift:520`), so this Section is always empty and none of
  those modifiers run.
- What the player sees: at step 3 they tap 下一步 with an empty name, or get the server's "name taken" answer, and
  `createNameError` is set. They fix the name, but the error never clears. `advanceCreate` returns early at
  `ClubOperationsViews.swift:1648` (`if createNameError != nil, !createChecking { return }`), so 下一步 does nothing
  from then on. Also:
  - the name is never checked when the field loses focus;
  - the server's 创建没有完成 / name-taken line never shows inline;
  - the pinned bar is published only by the step-header row's `onAppear`, so it keeps step 1's title and step;
  - the "checking name" state never shows.
- UI tests open the flat form, so they cannot see this.
- Repair: move this modifier chain onto a view that is always present in the stepped form, such as the step-header row
  (it already carries `onAppear { publishCreateBar() }`) or the List around the form.

**F3. Official event detail (player): 集合与联系 and 到场签到 never load, so there is no 签到码.** (ui-3, events)
- `App/PlayAreaPopupCloseSurfaces.swift:352-361`: `OfficialAttendanceSectionView` draws
  `else if !loaded { EmptyView() }` and puts `.task(id: eventID) { await load() }` on that Group. The comment there says
  "The task stays on this group". It does not run.
- Live wiring: `App/OfficialEventDetailView.swift:551` (player, `organizer: false`). The organiser console
  (`OfficialOrganizerConsoleView.swift:301`) works because its branch has rows.
- What the player sees: no meeting row, no host contact and no check-in chip or code on the event page.
- Repair: draw a skeleton row (or the meet section's loading state) in place of `EmptyView()`.

**F4. Club topic: the director board (导演台) never loads.** (ui-2, clubs)
- `App/ClubTopicDirectorMount.swift:52-53`: `content(model, host:)` with `.task { if model.projection == nil { await
  model.load() } }`. The model starts in `phase = "idle"` (`Core/PlayDirectorRuntime.swift:242`). With no projection,
  not "loading", and `loadState("idle") == nil`, `content` draws nothing.
- What the player sees: a club director sees no director block, so they cannot reach its tools, leaderboard, fallback
  or the team takeover (F13-F15 sit inside it).
- Repair: treat `"idle"` like `"loading"` (skeleton), or move the `.task` onto the parent.

**F5. Template detail from 我的模板 / publishing pages stays blank.** (ui-2, publishing)
- `App/MemberTemplateDetailView.swift:48-75`: `loading` starts `false` (line 30), `issue` and `detail` start nil, and
  every branch is an `else if`. So the page is empty, `.task(id: reader.scope) { await load() }` never runs, and there is
  nothing to pull to refresh.
- Live wiring: `SessionOwnedMemberTemplateDetailView` from `TemplateAuthoringLaunchView.swift:16/35`,
  `SessionPublishingModesView.swift:89`, `MyProjectTabViews.swift:415`, `OwnedTemplateConfigurationView.swift:91` and
  `MPReviewedPageScreen.swift:672`.
- What the player sees: an empty pushed page with no title.
- Repair: start with `loading = true`, or add a final `else` skeleton.

**F6. Order → free-explore bundle page stays blank.** (ui-3, orders)
- `App/FreeExploreBundleReadEntry.swift:61-79`: `FreeExploreBundleReadDestination` has no branch for "current, no
  model, not busy, not legacy, not failed". That is the state before the first read (`busy` starts false,
  `FreeExploreBundleReadHost.swift:48`), so `.task { await host.load() }` never runs.
- What the player sees: a blank page after tapping the bundle row, with no way to retry.
- Repair: a final `else` that draws `FreeExploreBundleLoadingSkeleton()`.

**F7. Participation → free-explore bundle page stays blank.** (ui-3, orders and sign-up)
- `App/PlayerJourneyViews.swift:250-269`: `ParticipationFreeExploreBundlePage` is the same shape and has the same fault as
  F6 (mounted at `PlayerJourneyViews.swift:188`).
- Repair: same as F6.

**F8. Project editor: the 条件 (condition) editor page stays blank.** (ui-2, publishing)
- `App/NativeAttributeAuthorConditionEditor.swift:52-66`: `NativeAttributeAuthorConditionCatalogDestination` starts with
  `host == nil`, `loading == false` and `failed == false`, so no branch draws. `.task(id: retry)` never runs, and the
  navigation title (on the same Group) is missing too.
- Repair: a final `else` skeleton, or start with `loading = true`.

**F9. Project editor: the attribute author page of a published project stays blank.** (ui-2, publishing)
- `App/NativeAttributeAuthorProjectHost.swift:297-320`: `NativeAttributeAuthorPublishedDestination` has the same shape as
  F8. `coordinator` is nil, `loading` and `failed` are false, and `.task(id: retry) { … host.load() }` never runs.
- Repair: same as F8.

### P2

**F10. Roam official arrival: the sign-up button never appears.** (ui-3, events and sign-up)
- `App/PlayerGapViews.swift:70-80`: `OfficialSignupCommandSection` builds its own flow in `.task(id: eventID)` only when no
  `sharedFlow` is passed. Its Group (`if let flow`) is empty until then, so the task never runs.
- Live wiring: `App/OfficialActionViews.swift:410-413` passes `sharedFlow: signupFlow`. From
  `RoamOfficialArrivalSection.swift:122` that is nil. The event detail page passes its own flow and works.
- What the player sees: on the roam arrival card of an official event that needs sign-up, the SIGNUP action is missing.
  The player can still sign up from the event detail page.
- Repair: create the flow in the parent, or draw a progress row while `flow == nil`.

**F11. Passport: the official-events card never appears.** (ui-1, passport)
- `App/PlayerGapViews.swift:200-209`: `OfficialRoamActiveCardView` uses `Group { if let card }` and
  `.task { card = await … }`. Mounted at `RoamPassportOverviewView.swift:18` and `:92`.
- What the player sees: no 官方活动 card on the passport page.
- Repair: a placeholder row while `card == nil` and not yet read, or move the read to the parent.

**F12. Club governance: the ban / transfer member card never appears.** (ui-2, clubs)
- `App/ClubOpsMemberActionCard.swift:37-91`: the card shows `if let roster, !roster.members.isEmpty … else if failed`, and
  the roster comes from `.task(id:) { await load() }`, which never runs. Mounted at `ClubGovernanceViews.swift:1846`.
- Repair: a skeleton row before the first read.

**F13. Director board: the generic ops section never appears.** (ui-2, clubs)
- `App/ClubTopicDirectorOpsSections.swift:43`: `if let control, !offeredActions.isEmpty` with `.task { control = … }`.
  It sits inside F4, so it shows up only once F4 is fixed.
- Repair: skeleton row while `control` is unread.

**F14. Director board: the 默认结局收尾 (plan fallback) section never appears.** (ui-2, clubs)
- `App/ClubTopicDirectorOpsSections.swift:192-217`: `if let status, status.known … if let result` with
  `.task { await reload() }`, which sets `status`.
- Repair: same as F13.

**F15. Director board: the team takeover (组队内鬼) section never appears.** (ui-2, clubs)
- `App/TeamSocialViews.swift:275-284`: `if !teams.isEmpty` with `.task { await load() }`. The two `.alert`s on that
  Group could not show either.
- Repair: skeleton row before the first read.

**F16. Cooperation list: chapter applications are never listed.** (ui-2, clubs; merchant cooperation)
- `App/CoopListParitySections.swift:19-40`: shows `if loading || failed || !visible.isEmpty`. All three start
  false/empty, so `.task { await load() }` never runs, and the loading and failure rows never show either.
  Mounted at `CooperationBrowserView.swift:72`.
- Repair: start with `loading = true`.

**F17. Cooperation list (received): official merchant invites are never listed.** (ui-2, clubs; merchant cooperation)
- `App/CoopListParitySections.swift:86`: `if failed || (loaded && !rows.isEmpty)` with a task that never runs. Mounted
  at `CooperationBrowserView.swift:90`. A merchant cannot see or answer platform invites here.
- Repair: skeleton row before the first read.

**F18. Merchant workbench: the 项目 (projects) strip never appears.** (merchant; no area owns merchant, ui-2 nearest)
- `App/MerchantWorkbenchProjectCards.swift:20-54`: `if let page … else if page == nil && loading`, where `loading`
  starts false. Mounted at `MerchantHomeView.swift:525`. The projects list is still reachable from its own row.
- Repair: start with `loading = true`.

**F19. City node, no permission: 申请入驻 (apply) never appears for an inactive merchant identity.** (merchant)
- `App/MerchantDecorR8Parity.swift:67`: `if inactive` with `.task { inactive = await probe?() ?? false }`. Mounted at
  `MerchantCityNodeHubView.swift:58`.
- Repair: move the probe to the parent (or to an always-present `Color.clear`).

**F20. Public merchant page: the city-node row and its favourite toggle never appear.** (merchant public page)
- `App/PlayerGapViews.swift:902`: `if let node` with `.task(id: merchantID)`. Mounted at
  `PublicMerchantHomeView.swift:287`.
- Repair: placeholder row before the first read.

**F21. Topic detail: the 组队 (teams) card never appears.** (ui-3, events)
- `App/TopicTeamsCard.swift:35-47`: `if !rows.isEmpty` with `.task(id: topic.id) { await load() }`. Mounted at
  `TopicDetailView.swift:972`.
- What the player sees: no nearby teams, and no way to reach the lobby from the topic page.
- Repair: read in the parent, or draw a placeholder row before the first answer.

**F22. Topic editor: 地点待办 (place to-dos) never appears, including the errors that block publishing.**
(ui-2, publishing)
- `App/TopicLocationTodosSection.swift:41`: `if let todos = model.todos` with `.task { await model.load() }`.
  `todos` starts nil (`Core/TopicTemplateAdoption.swift:422`). Mounted at `ProjectEditView.swift:751`.
- The author cannot see which stops block publishing. The template flow (`TemplateAdoptionViews.swift:71`) already got
  this repair: it reads in an always-present host.
- Repair: copy that store-and-host pattern.

**F23. Global search: unified search results are never added.** (ui-1, home and discover)
- `App/SocialRoamMounts.swift:321`: `if capabilities != nil, keywordOnly, !text.isEmpty, !items.isEmpty || failed`, and
  only the never-run `.task(id: key)` fills `items`. Mounted at `GlobalSearchView.swift:839`. `onRows` is never called
  either, so the host keeps its own lanes.
- Repair: read in the parent, or draw a placeholder row while a keyword search is pending.

**F24. Roam POI detail: the place extras (reviews, publish a review) never load.** (ui-1, roam)
- `App/RoamNearbyParityExtras.swift:136`: `binding` starts nil, and only `.task(id: poiID)` creates it. The live
  provider is set at `MPReviewedPageScreen.swift:1288`; the view is mounted at `RoamItemDetailView.swift:269`.
- Repair: create the binding in `init` / the parent, or draw a placeholder.

**F25. Map home: the 圣诞寻树 (Christmas hunt) entry card never appears.** (games / ui-1 home) **[repaired by `7081b8a7f2` (#1454)]**
- `App/MPGap/XmasHunt/XmasHuntEntry.swift:205`: `if live, let catalog`, where `live` starts false and only `.task`
  sets it. The 继续 (resume) row stays hidden too. Mounted at `NativeR2/MapHome/RoamMapHomeRoutes.swift:23`.
- This is seasonal and the season is now (25 Dec).
- Repair: run the probe from the parent, or draw a `Color.clear` host.

**F26. Social article: CMS images never show.** (ui-3, posts)
- `App/MPGap/PlayerContent/PlayerContentRound2Views.swift:187`: the phase starts `.waiting`, the Group draws only
  `.shown`, and the task that loads the image never runs. Mounted at `:163`. Every inline article image is missing (it
  takes no space, so the text still reads).
- Repair: draw a zero-height `Color.clear` while `.waiting` (outside a List that is safe here).

**F27. Team route run: the TEAM theme backpack never appears.** (games) **[repaired by `d2549d7071` (#1326)]**
- `App/PlayTeamBackpackView.swift:19`: `read` starts `.hidden` (`EmptyView()`), so `.task { await reload() }` never runs
  and `active` never turns true. Mounted at `PlayThemeBackpackView.swift:66`. The personal backpack is shown instead
  of the team one.
- Repair: start in a loading state with a row.

**F28. Play page: 已完成章节 (finished chapters no longer in the route) never appear.** (games) **[repaired by `7081b8a7f2` (#1454)]**
- `App/PlayCompletedHistorySection.swift:18`: `if !missing.isEmpty` with the history `.task`. Mounted at
  `PlayExperienceView.swift:922`.
- Repair: read in the parent, or draw a placeholder.

**F29. Play page (activity scope): the team trail / location-sharing block never appears.** (games) **[repaired by `7081b8a7f2`, open again: F41]**
- `App/PlayerGapViews.swift:399`: `model` is created inside `.task(id: activityID)`, and the Group needs `model`. The
  start-sharing button, consent sheet and recorder never run. Mounted at `PlayExperienceView.swift:3143`.
- Repair: create the model in the parent, or draw a placeholder.

**F30. Settings: the 发票 (invoice) row never appears, even when the backend switch is on.** (ui-1, profiles)
- `App/SettingsInvoiceEntry.swift:10-19`: `invoiceFeatureOn` starts false, and only the `.task` on the empty `content`
  sets it. The comment says there is no other row for invoices.
- Repair: put the `.task` on the settings list (the parent).

### P3

**F31. Roam history: the "server history unreadable, retry" notice never shows.** (ui-1, passport)
`App/RoamHistoryRemoteStatusBanner.swift:15`. The probe that would set `failedOwner` never runs. Mounted at
`RoamHistoryViews.swift:56/96`.

**F32. Square post detail: the live route map never loads.** (ui-3, posts)
`App/DesignSystem/CYSquareRouteMapCard.swift:22`. In `.idle` without a snapshot URL the card is empty. Mounted at
`SquareDetailView.swift:375` without a snapshot, so it is always empty.

**F33. Theme records / Christmas finale: the 再玩一次 (replay) button never appears.** (games) **[repaired by `d2549d7071` (#1326)]**
`App/PlayThemePresentation.swift:198`. `allowed` starts false. Mounted at `PlayThemeRecordsView.swift:176` and
`PlayExperienceView.swift:1759`.

**F34. Play page: ambient egg bubbles never appear; ambient tracking never starts.** (games) **[repaired by `7081b8a7f2` (#1454)]**
`App/PlayJourneyContentViews.swift:292`. Both `.task`s (location track and 1 s tick) hang on `if let egg`. Mounted at
`PlayExperienceView.swift:801`.

**F35. Merchant hub: the 门店相册 photo count never shows.** (merchant)
`App/MerchantDecorR8Parity.swift:160`. Mounted at `MerchantOperationsViews.swift:158`.

**F36. Template detail: image credits under the cover and nodes never show.** (ui-2, publishing)
`App/TopicTemplateUseSection.swift:145`. Mounted at `DiscoveryTemplateDetailView.swift:951/982`.

**F37. Creator centre: the maintenance / outcome rows never appear.** (ui-2, publishing)
`App/CreatorStudioMount.swift:36`. Both start `.hidden`. The backend does not serve these routes today, but the rows
would stay hidden after it does. Mounted at `CreatorContentViews.swift:343`.

**F38. Club home feed: the pass store card never appears.** (ui-3, orders)
`App/MPPassEntries.swift:43`. Hidden on iOS today anyway while `MPCommerceGate.purchasesEnabled` is off. Mounted at
`ClubHomeView.swift:87`.

**F39. Topic detail: the pass saving anchor never appears.** (ui-3, orders)
`App/MPPassEntries.swift:154`. Hidden on iOS today anyway (`passesSoldOnIOS`, QA-218). Mounted at
`TopicDetailView.swift:566`.

### Pictures

None. No page changed in this branch.

## Suspicions (not proven by reading)

- **S1**: `App/ClubLeadPrimaryActionView.swift:90`. The doc comment says the Section is "kept mounted while the parent
  clears its snapshot". It becomes empty then (no snapshot, no owner stage), so `onDisappear` →
  `controller.invalidate()` runs during the refresh. I could not prove what the player sees.
- **S2**: `App/CoopInviteSupplyStationSection.swift:32`. When the station pick is not `required`, `visible` needs a
  loading or failed state that only the never-run `loadAll` sets. Optional supply-station picks may never be
  offered or auto-filled.
- **S3**: `App/MerchantLedgerRedemptionsSection.swift:198` and `App/MerchantLedgerPP5Parity.swift:134`. Paging uses
  `onAppear` on the last row. A refund row whose `MerchantAftercareParity.ListRow` fails to parse is empty, so loading
  more would stop at it.
- **S4**: `App/NativeR2/Games/NativeGameKitsC.swift:740`. In an accusation stop with no board, clues, intro, slots or
  suspects, `publish(primaryAction)` never runs. That is probably harmless (there is nothing to accuse), but a stale
  bottom button from an earlier state would stay.
- **S5**: `App/RoamPOIActions.swift:312`. `onAppear { model.adopt(ownerID:poiID:) }` sits on rows that can all be hidden
  (for example an unpublished or completed node). A stored pending check-in would then not be adopted.
- **S6**: `App/SquareXcxPostCard.swift:224` (`SquareXcxUpcomingStrip`). This is the fault pattern, but I found no
  caller in App. It would fail once mounted.
- **S7**: `App/PlayerGapViews.swift:957` (`AssetCreditText`). This is the fault pattern, but it is used only by the design
  fixtures `g-asset-credit*`, whose screenshots would show nothing.
- **S8**: CheinUI pages whose `.ready` case draws nothing when the data is nil, which takes the toolbar (back / close)
  or the `.task` with it:
  - `L08Clubs/MeetupAlbumPage.swift:67`
  - `L18Publish/Studio2InviteJoinScreen.swift:31`
  - `L18Publish/Studio2InviteScreen.swift:30`
  - `L18Publish/Studio2PublicScreen.swift:64`

  This happens only if a store can be `.ready` with nil data. I did not prove that.
- **Preview only, not live**: `CheinUI/Sources/L11Checkout/Chrome.swift:101` (`L11SheetStage`). The stage starts with no
  sheet, so `onAppear(sync)` and `onChange(of: sheet?.id)` never run and no sheet would open. It is mounted only in the
  `L11CheckoutRoot` preview catalogue (`Catalog.swift:110-124`, PR #1104), so release builds are not affected. Previews
  and CheinHost pictures are.

## The contract check

- `Tests/ContractChecks/check_empty_host_triggers.py` is a textual checker. It flags a trigger modifier (`onAppear`,
  `task`, `onChange`, `onReceive`, preference, `toolbar`, `sheet` / `fullScreenCover` / `popover`, `alert`,
  `confirmationDialog`, `navigationDestination`, `onOpenURL`, `onDisappear`) whose host can be empty: a Group, a header-less
  Section, `EmptyView`, an `if` without `else`, a `switch` with an empty case, or a builder of the same file. It catches
  the pre-#1305 `NativeGameSensorKit` / `NativeGameTimedKit` (tested) and passes the repaired kits. An escape hatch is
  available: `// empty-host-ok: <reason>`. It takes about 6 s.
- `Tests/ContractChecks/test_empty_host_triggers.py` runs under unittest discovery (so the contract ratchet runs it too).
  - It has seven unit tests of the checker and four tree tests over App/ and CheinUI/Sources.
  - Every hit must be listed once: `ALLOWED` (46, each with a reason), `KNOWN_OPEN` (F1-F39) or `SUSPECTED` (S1-S8).
  - A new hit fails. An entry that is no longer hit also fails, so a repair removes its line.
  - Keys are `path::Type::host`, so they survive moved lines.

## Folders covered, and not covered

**Covered:**
- Pattern 1 (triggers on views that can be empty): every non-test, non-preview, non-fixture Swift file in `App/` and
  `CheinUI/Sources/`, with the checker. I then read all 97 hits by hand.
- Pattern 2: a grep sweep of App and CheinUI/Sources for buttons with an empty action or a TODO. Every one I found is a
  deliberately disabled status button (`.disabled(true)`), so there is no finding.
- Pattern 4: a sweep for fixture or sample readers in live code. Every one is behind `#if DEBUG`, a UI-test argument or
  `CheinData.samplesAllowed` (always false in Release; `releaseSamplePages` is empty). No finding.
- Pattern 5: only where it is the same fault (F3-F9 are blank pages with no error and no retry).

**Not covered:**
- Pattern 3 (success shown before or without a server answer) was not swept.
- Default no-op closures (`var onX: () -> Void = {}`) that the App never fills in were not traced across the App target.
- Pattern 5 outside this fault was not swept.
- `Core/`, `CheinHost/` and `LiveActivityWidget/` were not covered. They are outside App/ and CheinUI/.

**Skipped by rule:** dice story play, Monopoly, Mist and Orienteering. The checker hit none of their files.
`TeamTrailSection` (F29) is the general play page's team block, not the Orienteering game. Its environment key is
named for city orientation.

**Security:** none found.
