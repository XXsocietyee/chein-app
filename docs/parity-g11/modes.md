# G11-modes: roam, fog, free explore and City Monopoly on the design system

Branch `parity/g11-modes`, from `origin/parity/g11-ds` (`74c868fba`, which has `feat(ds): G11 设计系统 API v1`).
Spec `docs/design-ref/DESIGN-SYSTEM.md` (on `parity/g1-briefs`), usage guide `docs/design-system.md`.
This lane changes the system only. Copy, keys, identifiers and flows are unchanged, except where a confirm moved
from a system dialog or an inline card into a sheet (listed in section 2).

`origin/parity/g11-ds` at `31eb3e41e` (`feat(ds): G11 设计系统 v2（业主审阅）`) is merged in; section 2c lists what
section 6 of the spec changed here. The "After" column below was written under v1: where it says M or S, the button
is now the one 52 pt size.

## 1. Screens: before, after, lint count

Lint = `tools/check_design_lint.py` G11 hits in the file (system button style, custom button style, light background).

| Screen (MP source) | File | Before | After | Lint before → after |
|---|---|---|---|---|
| Roam home, legacy browser (`pages/roam`) | `RoamBrowserView.swift` | 走起 as a system capsule button; rules and map as a hand-made 50 pt material circle with a shadow (`RoamMapGlassControl`) | 走起 is the L primary; rules and map are `CYGlassIconLabel` (44 pt round glass). `RoamMapGlassControl` removed | 3 → 0 |
| Roam map home panel (`pages/roam`) | `NativeR2/MapHome/RoamMapHomeSheet.swift` | system bordered / prominent / borderless buttons | primary and secondary M or L, text S | 12 → 0 |
| Roam place card | `NativeR2/MapHome/RoamMapHomePlaceCard.swift` | bordered action tiles, `xmark.circle.fill` close | secondary M tiles, `CYPopCloseButton` | 4 → 0 |
| Roam place note | `NativeR2/MapHome/RoamMapHomePlaceNote.swift` | borderless icon | plain icon button, 44 pt target | 1 → 0 |
| Official routes (`subpackageRoam/official-routes`) | `NativeR2/MapHome/RoamMapHomeRoutes.swift` | system buttons, `xmark.circle.fill` close | DS buttons, `CYPopCloseButton` | 3 → 0 |
| Roam live + fog (`pages/roam` live) | `RoamLiveSessionView.swift` | system buttons; 结束漫游 confirm as a system dialog | start / pause / resume L primary, finish L destructive; the finish confirm is a `CYSheet` with pinned buttons | 13 → 0 |
| Roam live address search | `RoamLiveAddressSearch.swift` | borderless 导航 | text S | 1 → 0 |
| In-roam tools (`subpackageRoam` tools / settings) | `MPGap/PlayRoam/RoamSessionToolsSheetView.swift` | prominent state action; clear-cache and presence consent as system dialogs | state action M in `CYStateActions`; both confirms are `CYSheet`s | 2 → 0 |
| Roam POI card pieces | `MPGap/PlayRoam/PlayRoamRound2Views.swift` | bordered row of three | secondary M, full width | 5 → 0 |
| Roam finish report (`subpackageRoam/settle`) | `RoamFinishReportView.swift` | bordered share, prominent done, borderless link | secondary L, primary L, text M | 7 → 0 |
| Roam history and session (`subpackageRoam/history`, `scene-roam-session`) | `RoamHistoryViews.swift` | prominent buttons | primary M / L | 3 → 0 |
| Place detail (`subpackageRoam/poi-detail`) | `RoamItemDetailView.swift`, `RoamPlaceHeaderView.swift`, `RoamPOIActions.swift` | bordered capsules, `.controlSize(.regular)` | primary / secondary M; no control size | 9 → 0 |
| Nearby (`subpackageRoam/nearby`) | `RoamNearbyParityExtras.swift`, `SocialRoamMounts.swift` | bordered / borderless | secondary M, text S, plain icon | 4 → 0 |
| Official tasks and arrival (`scene-roam-task-list`) | `RoamOfficialTasksView.swift`, `RoamOfficialArrivalSection.swift` | bordered, borderless ✕ glyph | secondary M, `CYPopCloseButton` | 3 → 0 |
| Roam states (shared) | `RoamExperienceComponents.swift` | large system retry / sign-in | secondary M retry, primary M sign-in in `CYStateActions` | 4 → 0 |
| Stamp album, stamp send (`scene-roam-stamp-album`, citystamp) | `RoamStampViews.swift`, `RoamSubpageParityViews.swift`, `RoamReceivedStampSectionView.swift`, `RoamReceivedStampMetadataView.swift` | prominent buttons; hide-stamp confirm as a system dialog | primary M; the hide confirm is a `CYSheet` | 7 → 0 |
| Roam passport tools (capsule, goals, recap, history) | `RoamPassportPrivateToolsViews.swift`, `RoamPassportToolsViews.swift`, `RoamPassportHistoryView.swift` | borderless links, tinted bordered presets | text S; presets are S chips (chosen = primary); plain month arrows | 8 → 0 |
| Share-link revoke row | `RoamPlayerExtrasViews.swift` | system dialog | `CYSheet` with destructive + cancel | 0 → 0 |
| Free explore map-first home (`subpackageMember/free-explore`) | `NativeR2/FreeExplore/NativeFreeExploreMapView.swift` | system buttons, `.controlSize(.regular)`; open-in-maps review as a system dialog | DS buttons; the review is a `CYSheet` | 9 → 0 |
| Free explore arrival sheet | `NativeR2/FreeExplore/NativeFreeExploreArrivalSheet.swift` | system buttons | DS buttons | 6 → 0 |
| Free explore bundle detail and catalog | `NativeR2/FreeExplore/NativeFreeExploreBundleDetailView.swift`, `MPGap/Member/FreeExploreBundleGapSections.swift`, `FreeExploreReceiptResolveScreen.swift` | system buttons | DS buttons; sign-in state action M | 8 → 0 |
| Free explore stamps | `NativeR2/FreeExplore/NativeStampAlbumView.swift`, `NativeStampCaptureView.swift` | system buttons | DS buttons | 8 → 0 |
| Free explore store visit (到店) | `FreeExplorationViews.swift` | purpose confirm as a system alert | `CYSheet` with confirm + cancel | 0 → 0 |
| Free explore ending footprint card (share image) | `MPGap/PlayRoam/FreeExplorationEndingLetter.swift` | white card, forced light scheme | player black card, dark scheme | 2 → 0 |
| City Monopoly in-play panel (city-game) | `CityGamePanel.swift` | system buttons; the action review was an inline card with L buttons | DS buttons; the review is a `CYSheet` (title, facts, M confirm / cancel pinned) driven by the coordinator | 11 → 0 |
| City Monopoly map (monopoly pages) | `CityKit/CityLiveOnMap.swift`, `CityKit/CityRoamRootView.swift`, `CityKit/CityMapLayer.swift` | prominent + tint; white lock badge | primary L; badge on `CYDS.Tone.accent / onAccent` | 5 → 0 |
| Roam fixtures | `DesignFixtures/D6Fixtures.swift` | copies of the old controls | `CYGlassIconButton`, DS buttons | 4 → 0 |

Totals for these files: **142 → 0**. Whole tree: system button style 2041 → 1902, light background 19 → 16, in 551 → 513 files (v1 kinds, before the v2 merge).
`tools/design_lint_baseline.json` is ratcheted down with `--update`.

Not touched, another lane's files in the same folder: `MPGap/PlayRoam/PlayCompanionBoardView.swift` (2),
`PlayEmptyStateCard.swift` (8), `PlayLeadBar.swift` (1), `PlayToolsAndLeadSheetView.swift` (play chrome, G11-play).

## 2. Confirms moved into sheets

| Confirm | Was | Now |
|---|---|---|
| 结束本次漫游? (`roam.live.finish.confirm`) | `confirmationDialog` | `CYSheet`, destructive M + cancel M pinned |
| Clear roam cache (`roamTools.clearCache.*`) | `confirmationDialog` | `CYSheet` |
| Presence sharing consent (`roamTools.presence.*`) | `confirmationDialog` | `CYSheet` |
| Open in maps review (`platform.map.review`) | `confirmationDialog` | `CYSheet` |
| Revoke all share links | `confirmationDialog` | `CYSheet`; a 取消 (`action.cancel`) button is now visible (the system dialog added its own) |
| Hide a received stamp (`roam.stamp.hide`) | `confirmationDialog` | `CYSheet`, same added cancel |
| Free-explore visit purpose (`playFree.visit.purposeTitle`) | `alert` | `CYSheet` |
| City Monopoly action review (`cityGame.review`, `cityGame.confirm`, `cityGame.cancel`) | inline card in the panel | `CYSheet`; closing the sheet calls `cancelReview()` |
| Seal a time capsule (`roam.capsule.confirmSeal`) | `confirmationDialog` | `CYSheet`; closing it calls `cancelReview()` |
| Delete a capsule (`roam.capsule.confirmDelete`) | `confirmationDialog` | `CYSheet`, destructive + 暂不 |
| Cancel an exploration goal (`roam.goals.confirmCancel`) | `confirmationDialog` | `CYSheet`, destructive + keep |
| Capsule not yet open (`roam.capsule.lockedTip`) | `alert` | `CYSheet` with one button |

`RoamPassportPrivateToolsFlowTests` now taps the capsule and goal confirms by identifier instead of `app.sheets.buttons[...]`,
and `tools/check_roam_private_tools.py` checks the sheet form of those confirms.

## 2b. Map pins and the pop-out place card (DESIGN-SYSTEM.md §6.10, `refs-1201/places.jpg`)

New in `App/DesignSystem/CYMapChrome.swift`: `CYPhotoPin` (40 pt round photo or symbol disc, white ring, label bubble),
`CYPinPlaceCard` (photo, name, one meta line) and `CYPhotoPinCallout` (the pin, with the card springing out of it
while the map selects it; a fade under Reduce Motion).

| Map | File | Before | After |
|---|---|---|---|
| Roam home | `NativeR2/MapHome/RoamMapHomeView.swift` | system balloon `Marker`s tinted per kind | photo pins (`pin.imageURL` when the server sent one, else the kind symbol) with the title as label; the selected pin pops a card with the kind line. Numbered official-route stops keep the monogram marker |
| Roam live | `RoamLiveSessionView.swift` | a photo disc only for shops with a cover, system markers for the rest | every place and shop is a photo pin; the picked pin pops a card (address, or 商家) |
| Free explore map-first home | `NativeR2/FreeExplore/NativeFreeExploreMapView.swift` | coloured SF Symbol per stop state | round pin with the store name and a state symbol; done stops recede; the picked pin pops a card with the state |

Selection still drives what it drove before (the bottom panel / 附近 list); the card is display only.
The City Monopoly map keeps its own tile pins.

## 2c. Section 6 (owner verdicts) applied after the v2 merge

| Rule | In this lane |
|---|---|
| 1. One button size, 52 pt | Every `.cy(kind, .m / .s)` and `size: .s` in the lane's files is `.l`. `button size` lint: 0 in these files. Text buttons are the v2 blue link |
| 1. Full width or equal-width pair | Sheet footers, page primaries and the three-button POI row are full width. Buttons that hugged their label before (place-header capsules, row actions, state actions) still pass `fullWidth: false`; widening them needs a look at the screens |
| 2. Native glass | `cyGlass(in:)` replaces the picked materials on the roam home chip, weather chip, finish-report map control, passport history and stamp metadata bars, and the City Monopoly map chips, HUD and round control (9 sites; the hand-drawn hairline strokes on three of them are gone). `raw material` lint in these files: 14 → 5 |
| 4. Floating sheets, no ✕ | Comes with `CYSheet`: all twelve confirm sheets float and have no ✕; each keeps a cancel button |
| 5. Chips with icons | No `CYChip` / `CYChipRow` call site in this lane. The roam home 附近 filter is still the system segmented `Picker` |
| 6. Photo cards | The pin's pop-out place card is a `CYPhotoCard` when the place has a photo (name and meta on the progressive blur) |
| 3. Floating page primary | No `CYFooterBar` in the lane's files (`footer bar` lint 0). `RoamFinishReportView` still pins Share / Done on a `.bar` background |
| 10. Pins and place card | Section 2b |

Still raw materials (5): `CityPropertySheet.swift` (2) and `CityRoamRootView.swift` (2) choose between a solid fill and a
material as a `ShapeStyle` depending on the sheet detent, which `cyGlass` cannot express; `MPGap/PlayRoam/PlayRunNoticeBanner.swift` (1)
is play chrome.

Invite card (`refs-1201/invite.jpg`): no screen in this lane gathers a team before a route. The gathering curtain is on
the play page (lane G11-play); roam's nearby-teams list has no member positions or ETA to draw. Nothing added here.

## 3. Screenshot fixtures and shot ids

`App/DesignFixtures/ParityShotsFixtures.swift` (new `shots-` ids, each mounts an existing host) and
`Tests/AppUITests/ParityShotsUITests.swift` (a `Shot` can now carry extra launch arguments).

| Shot id | Fixture | Extra launch arguments / step | Screen |
|---|---|---|---|
| `24-roam-live` | `shots-roam-live` | | real `RoamLiveSessionView` on the synthetic `RoamLiveFixture` controller |
| `25-roam-fog` | `shots-roam-fog` | | fog engine over the dark basemap, about 25 % explored |
| `26-free-explore-pack` | `shots-free-explore` | `--uitesting-play-experience-scenario mode2` | the shipping free-explore page (card pack) |
| `27-free-explore-map` | `shots-free-explore` | the same + `-nativeR2.freeExploreMapHome YES` | free-explore map-first home |
| `28-free-explore-place-card` | `shots-free-explore` | the same, then tap `playFree.store.701` | place (store) card |
| `29-monopoly-board` | `shots-monopoly-board` | | City Monopoly board list |
| `30-monopoly-property` | `shots-monopoly-property` | | City Monopoly map with the property sheet |
| `31-monopoly-panel` | `shots-monopoly-panel` | | in-play city game panel |

The mode-2 synthetic run has English placeholder names ("Synthetic shop"); the chrome is zh-Hans.

## 4. Checks run here

| Check | Result |
|---|---|
| `python3 tools/check_design_lint.py` | PASS; 0 hits in this lane's files |
| `python3 tools/check_design_consistency.py` | PASS. One stale `allowed` entry removed (`RoamBrowserView.swift` card shadow: the shadowed control is gone) |
| Contract checks that name a changed file (`Tests/ContractChecks`, `tools/tests`, `tools/check_*.py`) | Same failures as on the base branch, no new ones (`test_g4_known_gaps`, `test_accessibility_hardening_wave`, `test_appsec_review`, `test_wallet_ui_first_current_bindings`, `test_roam_paused_accessibility_ids`, `test_roam_camera_context`, `test_play_experience_contracts`, `check_media_destinations.py` fail on both). Two pinned source strings were updated to the new style: `test_roam_audit_p1_location_maps.py`, `test_city_game_base.py` |
| `tools/check_design_fixture_release_exclusion.py` | FAIL on the base branch too (the audit lists `ParityShotsLookReader`, which is no longer declared). This lane adds no fixture type, so it does not change that result |
| `python3 -B tools/current_ci.py refresh --base 24bc3b29… --required-since 2c2b9d74…`, then `check` | `CURRENT_LEDGER_WRITTEN`, `PASS_CURRENT_SOURCE_LEDGER` |
| Swift build, unit tests, UI tests, screenshots | **Not run.** No macOS / Xcode in this session and no CI workflow triggers on this branch |

## 5. Not done / open

| Item | Why |
|---|---|
| Compile | Every edit was reviewed by hand only. The riskiest ones are the `CYSheet` confirms, the `CityGamePanel` review sheet and the new photo-pin components |
| UI tests that expect the old presentations | `CityGameFlowTests` and `WorkflowJourneyGoldenPathUITests` look up `cityGame.review` / `cityGame.confirm` by identifier, which are kept on the sheet, but were not run. Any test that reached the seven converted dialogs through `app.sheets` / `app.alerts` would need the identifier instead; a search of the roam UI tests found none |
| Section 6 leftovers | The roam home filter is not on icon chips; hugging buttons are not widened; `RoamFinishReportView` keeps its bottom bar; four City Monopoly surfaces keep a raw material (section 2c) |
| The pop-out card over other pins | MapKit decides annotation draw order; the card may sit under a neighbouring pin. Needs a simulator look |
| Text-entry alerts (square share text, POI answer) | They need a form sheet with a field. Not converted |
| POI quiz choice and the two map-app chooser dialogs (`RoamPOIActions`, `RoamMapHomePlaceCard`, `RoamLiveAddressSearch`) | Option lists for `CYOptionSheet`. Their cancel path resets model state (`disarmReverify`, `navigateTarget`), which a swipe-dismissed sheet would skip; left for the v2 option sheet and a simulator run |
| `ContentUnavailableView` states (64 in scope) | Kept: `check_design_consistency.py` treats it as the one state pattern, with `CYStateActions`. Not replaced by `CYEmptyState` / `CYErrorState` |
| Raw `.font(.headline)`-style text styles (about 220 in scope) | Covered by the typography ratchet, which passes; not swept to `.cyText` here |
| `GroupBox` cards in `CityGamePanel` | Still system `GroupBox`; nested fills could not be checked without a render |
| City Monopoly `CityTokens` night palette (board, deed, dice screens) | Unchanged. Whether the board keeps its own palette or moves to plain player black is an owner call |
| 17 plain `.sheet(` call sites in scope | Left. The persistent map panels (roam live session panel, free-explore panel) use `.sheet` on purpose so the map behind them does not recede; the others keep the system grab bar and their own headers |
| `RoamPassportPrivateToolsFlowTests` "Create goal" step | The test still expects a confirmation sheet for creating a goal, which the app removed earlier (TGOALS-r11-1). Not from this lane; left as found |
| MP comparison | Content was not re-compared with the `chengyin` mini-program in this pass; nothing in content or copy was changed |

STATUS: PARTIAL, NOT COMPILED - design-system v2 is merged and section 6 is applied where the lane has the matching
component: one 52 pt button size, native glass, floating sheets without ✕, the photo card on the pop-out place card.
v1 lint in the lane's files is at zero (142 → 0), `button size` and `footer bar` are at zero, `raw material` is 14 → 5.
Twelve confirms and notices are sheets with pinned buttons, the roam and free-explore maps have round photo pins with
a pop-out place card, and shots 24–31 are in the parity-shots harness. Python gates pass and the ledger is refreshed.
Open: Swift compile, UI tests and screenshots (no macOS here); icon chips for the roam home filter, widening of hugging
buttons and the finish-report bar; the option-list and text-entry dialogs; the state / typography sweeps.
