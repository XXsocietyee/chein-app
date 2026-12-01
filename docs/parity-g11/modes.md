# G11-modes: roam, fog, free explore and City Monopoly on the design system

Branch `parity/g11-modes`, from `origin/parity/g11-ds` (`74c868fba`, which has `feat(ds): G11 设计系统 API v1`).
Spec `docs/design-ref/DESIGN-SYSTEM.md` (on `parity/g1-briefs`), usage guide `docs/design-system.md`.
This lane changes the system only. Copy, keys, identifiers and flows are unchanged, except where a confirm moved
from a system dialog or an inline card into a sheet (listed in section 2).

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

Totals for these files: **142 → 0**. Whole tree: system button style 2041 → 1902, light background 19 → 16, in 551 → 513 files.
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
| Compile | Every edit was reviewed by hand only. The riskiest ones are the eight `CYSheet` confirms and the `CityGamePanel` review sheet |
| UI tests that expect the old presentations | `CityGameFlowTests` and `WorkflowJourneyGoldenPathUITests` look up `cityGame.review` / `cityGame.confirm` by identifier, which are kept on the sheet, but were not run. Any test that reached the seven converted dialogs through `app.sheets` / `app.alerts` would need the identifier instead; a search of the roam UI tests found none |
| Capsule seal, capsule delete and goal cancel confirms (`RoamPassportPrivateToolsViews.swift`) | Left as system dialogs: `RoamPassportPrivateToolsFlowTests` taps them through `app.sheets.buttons[...]`, and their bindings cancel the model on dismiss, so the move needs a simulator run |
| Text-entry alerts (square share text, POI answer) and the POI quiz choice dialog | They need a form sheet with a field, not a two-button confirm. Not converted |
| Map-app chooser dialogs (`RoamMapHomePlaceCard`, `RoamLiveAddressSearch`) | Option lists; they belong on `CYOptionSheet`. Not converted |
| `ContentUnavailableView` states (64 in scope) | Kept: `check_design_consistency.py` treats it as the one state pattern, with `CYStateActions`. Not replaced by `CYEmptyState` / `CYErrorState` |
| Raw `.font(.headline)`-style text styles (about 220 in scope) | Covered by the typography ratchet, which passes; not swept to `.cyText` here |
| `GroupBox` cards in `CityGamePanel` | Still system `GroupBox`; nested fills could not be checked without a render |
| City Monopoly `CityTokens` night palette (board, deed, dice screens) | Unchanged. Whether the board keeps its own palette or moves to plain player black is an owner call |
| 17 plain `.sheet(` call sites in scope | Not moved to `.cySheet` / `CYSheet` chrome; the window is forced dark by the role root, so they are dark, but they keep the system grab bar and their own headers |
| MP comparison | Content was not re-compared with the `chengyin` mini-program in this pass; nothing in content or copy was changed |

STATUS: PARTIAL, NOT COMPILED - all G11 lint hits in the roam, fog, free-explore and City Monopoly files are at zero
(142 → 0), eight confirms are sheets with pinned buttons, map and media controls use the round glass / close
components, the free-explore share card is player black, and shots 24–31 are in the parity-shots harness. Python
gates pass and the ledger is refreshed. Open: Swift compile, UI tests and screenshots (no macOS here), the remaining
system dialogs and plain sheets listed above, and the state / typography sweeps.
