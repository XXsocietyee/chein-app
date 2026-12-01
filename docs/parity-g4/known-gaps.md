# G4 known gaps (lane `parity/g4-known-gaps`)

Scope: the "Known gaps and real defects still open" table in `docs/release/launch-readiness.md` §6 and the
"REAL DEFECTS / not fixed" lists in `docs/release/receipts/contract-backlog-1..5.md`, on `origin/ui/combined-r7`
(`f2dec317e`). Every row was re-checked against the current tree; many had already been closed by later merges.
MP = XXsocietyee/chengyin `feature/wave2-integrated-1130` (`2129db13`), `chengyinhub-xcx/`.

Row test: `Tests/ContractChecks/test_g4_known_gaps.py` (each test name starts with the row id).

## Rows

| id | gap (§6 / backlog) | MP evidence | app evidence (now) | verdict | fix commit |
|---|---|---|---|---|---|
| KG-01 | Roam hub UITests red (17) | n/a | `Tests/AppUITests/Roam*FlowTests` need child-screen identifiers in `App/Roam*` | **for G1** (Roam* views are G1-owned; needs device/hands-on) | — |
| KG-02 | Blacklist original identities + `blacklist.historical` not rendered (backlog-3 #1) | MP has no blacklist recovery screen (app-only safety copy) | `App/NativeBlacklistView.swift:84-111,177` renders peer id, expected block id, request UUID and `blacklist.historical` | OK (closed earlier) | test `test_kg02_*` |
| KG-03 | Channel appeal "receipt is not reversal" copy (backlog-3 #2) | — | `App/NativeChannelAppealEntry.swift:131,137` | OK (closed earlier) | test `test_kg03_*` |
| KG-04 | Merchant template metadata hints (backlog-3 #3) | — | `App/MerchantOperationsEditor.swift:240-241,529-530` | OK (closed earlier) | test `test_kg04_*` |
| KG-05 | Merchant coupon runtime UITests skipped (6) | — | merchant surface hidden in the player shell for v1 | **GATED-owner**: re-enable together with the merchant release; the tests are kept, not deleted | — |
| KG-06 | Shop NPC retry copy over-promises (backlog-3 #4) | — | catalog `shopNPC.retryNotice` now: "Retrying resends the same question; it doesn't cancel the earlier one" / 并不代表先前请求已撤销; rendered `App/ShopNPCView.swift:252` | OK (closed earlier) | test `test_kg06_*` |
| KG-07 | `ticketWallet.readOnly` not rendered (backlog-5) | MP signup wallet has no such footnote; refund exists (`/api/registration/cancel-refund`, OWN-OPT-012), so the sentence would now be false | `App/TicketWalletView.swift` does not render it (decision X11, pinned in `test_native_design_motion`) | OK (closed by decision: MP has none) | test `test_kg07_*` |
| KG-08 | Wallet withdrawal label (backlog-5; owner to-do #7) | `subpackageA/pages/assetcenter/analysis/index.wxml:17` labels the tab 提现 | `Resources/WalletIncomeAnalysis.xcstrings` zh 提现 (= MP), en "Withdrawal request debits"; rendered `App/WalletIncomeAnalysisView.swift:214` | OK. Owner to-do #7 (提现申请扣款) is answered by MP: zh stays 提现 | test `test_kg08_*` |
| KG-09a | Per-row ticket notices cancelled/expired/unknown (backlog-1 #1) | MP signup tap toasts 票已取消 / 票已过期 / 票状态待确认 | `Core/TicketWalletSourceNotice.swift:8`, `App/TicketWalletView.swift:411-415` | OK (closed earlier) | test `test_kg09_*` |
| KG-09b | Anonymous growth leaderboard route marked `.missing` (backlog-1 #2) | — | `Core/ChinaReviewedRouteCapability.swift:1232` `.liveInProduction` | OK (closed earlier) | test `test_kg09_*` |
| KG-09c | Shortened disclosure copy: shopNPC voice/transmission, roam history | — | catalog again mentions microphone access, transcription/AI cost, "It has not been replaced" | OK (closed earlier) | — |
| KG-09d | `playkit.pricePair.currentChoice` lost "not a result" | — | catalog key used by PlayKit views | **for G1** (PlayKit* owned by G1; copy-only) | — |
| KG-10a | `walking.saved.notice` lost "no route/travel history saved" (backlog-2) | MP has no saved-destination feature (app-only copy) | `NativeWalkingNavigationFactory.saveDestination` stores only the destination reference, so the sentence is true | **FIXED**: en "Destination saved on this phone. No route or trip history is saved." / zh 目的地已保存在本机，不会保存路线或行程记录。 (en/zh width check passes) | `e34e949a2` |
| KG-10b | Official event dates used the viewer time zone (backlog-2) | `pages/activity/official-detail/index.js:4,116` formats with `chinaParts` (fixed UTC+8, `utils/datetime.js:149`) | `App/OfficialEventComponents.swift` `OfficialEventTimeValue` now formats in `BeijingServerTime.beijing` (Asia/Shanghai) | **FIXED** (BUG) | `e34e949a2` |
| KG-11a | `cityGame.points.existing` not rendered (backlog-5) | MP/backend have no city game (no `/api/city-game` in chengyin); app-only copy | `App/CityGamePanel.swift` shows it under the stat tiles | **FIXED** | `e34e949a2` |
| KG-11b | `cityGame.notEnabled` not rendered | — | Deliberate: without the CITY lease the whole section is hidden (`CityGameSlot`), and a read failure already says `cityGame.notice.unavailable` | OK (kept as documented orphan) | — |
| KG-11c | `merchantCityNode.create.templateUnavailable` / `mapUnavailable` not rendered | — | `App/MerchantCityNodeCreateView.swift`: shown when the configure button can never open (`handoffFactory == nil` or binding cannot open) and when map search is unavailable (`!canChoose`) | **FIXED** (buttons were silently grey) | `e34e949a2` |
| KG-11d | `templateAuthor.existingEditUnavailable` not rendered | — | template authoring views are `App/Template*` | **for G1** | — |
| KG-11e | `projectEdit.saleStoredOnly` lost device-time-zone sentence | MP `pages/publish/fabu/step3.wxml:206-211` shows the two dates with no note; backend only validates end ≥ start (`OmsTicketWriteValidator.java:76`) | the editor shows no note, like MP | OK (MP-first, no change) | — |
| KG-11f | Orphan strings `merchant.preparation.hint/omissionHint`, `projectCityNodeRemoval.scope`, `clubOps.customers.unknown*` (backlog-1 #3, #6) | — | unused catalog rows; behaviour enforced in Core | OK (no user-visible defect; left in catalog) | — |
| KG-12 | Remaining contract failures | — | see "Contract suite" below | **BLOCKED** for 46 merchant change-scope proofs | — |
| KG-13 | Today card shows only "Start a roam" | MP home has no Today card | ticket source is wired (`App/SessionHomeFeedView.swift:434-440`); the club-event candidate needs a backend start-date field (owner to-do #10) | **BLOCKED-backend** (club event) | — |
| KG-14 | Light/glass visuals, 120 Hz, VoiceOver paging, Reduce Motion | — | — | **BLOCKED**: needs a real-device pass | — |
| KG-15 | Map chrome contrast over live tiles | — | — | **BLOCKED**: needs live tiles on a device | — |
| KG-16 | `ios-current-ci` ledger not refreshed | — | — | **BLOCKED**: needs an Xcode Cloud run (no toolchain here) | — |

## Contract suite (KG-12)

`python3 tools/contract_ratchet.py --check` at the lane base: **46 failing, baseline 46** (down from 194 in the
launch-readiness doc through earlier lanes). After this lane: see the last ratchet line below. No check was
weakened. The only pins changed are two orphan allow-lists, which got *narrower* because the strings are rendered
again (`test_city_game_base`, `test_w2_19_cityNode`), and the walking copy pin (`test_walking_navigation_contracts`),
which moved with the reviewed KG-10a copy change.

All 46 remaining failures are change-scope proofs on the merchant workspace, which is hidden in the player shell for v1:

| module | count | why it fails | why not re-pinned |
|---|---|---|---|
| `test_merchant_business_access_lifetime` | 25 | `setUp` rebuilds a frozen `MerchantBusinessViews.swift` through the `merchant_customer_empty_inverse` byte chain, which no longer matches ("Unknown customer-empty source") | the chain hashes whole files touched by many unreviewed merchant edits; regenerating it would bless them without review |
| `test_merchant_business_fixture_ownership` | 2 | same chain | same |
| `test_merchant_customer_empty_recovery`, `test_merchant_discovery_redemption_contracts`, `test_merchant_project_browser`, `test_merchant_redemption_filter` | 4 | whole-file byte inverses | same |
| `test_merchant_aftercare_decision_change`, `test_merchant_aftercare_evidence_flow` | 3 | whole-file byte inverses | same |
| `test_merchant_operator_invitation_receipt`, `test_merchant_review_draft_return`, `test_merchant_station_live_code`, `test_merchant_station_submission_import` | 10 | whole-file byte inverses | same (2 already tagged `# merchant release`) |
| `test_c07_fulfillment_projections` | 2 | git-diff whitelist against a branch that is not in this tree | env |
| `test_merchant_project_workspace_entry` | 1 (module error) | `club_customer_directory_admission` refuses because `.github/workflows/native-ios.yml` changed | frozen admission chain |

BLOCKED reason: these need a merchant-release reviewer to port the behaviour assertions inside them to live sources
(as `debt-r3` did for the profile modules) before the byte proofs are retired. That is merchant-release work, not
player-launch work, and the behaviour they guard is behind the hidden merchant shell.

## Decisions used (proposed defaults)

- MP-first copy and behaviour (SUPPLEMENT.md §Refresh 3 preamble: "Where the owner docs are silent or wrong, the mini-program is the reference"): KG-08 (提现), KG-10b (China time), KG-07 and KG-11e (no note because MP has none).
- `OWN-OPT-012` (player refund is cancel-refund, ALREADY-DONE): makes the `ticketWallet.readOnly` sentence untrue, so it stays off (KG-07).
- `OWN-D-09` (native matches MP pages; no new pages): no screen was added.
- Merchant surface stays hidden for v1 (launch-readiness §3/§6): KG-05 and the KG-12 merchant proofs are left for the merchant release.

## For G1

- KG-01 Roam hub UITests: child-screen identifiers (history.record row, recovery TextField, tiles.load) and the album row reachability in `App/Roam*`.
- KG-09d `playkit.pricePair.currentChoice` ("Your pick") lost "not a result".
- KG-11d `templateAuthor.existingEditUnavailable` is not rendered by `App/Template*` authoring views.

## Counts

OK (already closed, verified + cited) 12 · FIXED 4 (KG-10a, KG-10b, KG-11a, KG-11c) · for G1 3 · GATED-owner 1 · BLOCKED 5 (KG-12, KG-13, KG-14, KG-15, KG-16).

## Owner decisions needed

1. Merchant release: who ports the 46 merchant change-scope proofs (KG-12) and re-enables the 6 coupon UITests (KG-05).
2. Backend start-date field for club events so the Today card can show "See event" (KG-13, owner to-do #10).
3. Device pass for KG-14/KG-15 and an Xcode Cloud run for KG-16.

RATCHET: `python3 tools/contract_ratchet.py --check` on the lane tip = 46 failing, baseline 46, new 0, fixed 0 (baseline unchanged; new module test_g4_known_gaps passes 10/10). `tools/check_scaffold.py` PASS.

STATUS: PARTIAL - 16 rows: 12 verified closed, 4 fixed (China-time official dates, walking privacy line, city points line, city-node unavailable notes); 3 for G1; KG-05 gated; KG-12..16 blocked (merchant proofs need a merchant-release reviewer, backend field, device/CI)
