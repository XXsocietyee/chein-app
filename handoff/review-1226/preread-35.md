# Pre-read 35 — run 2026-12-26 17:03 UTC (in progress)

First reader only. Verdicts are proposals for the review lead. Nothing compiled. Python contract checks were run where a block says so, on the PR head and on its base, and only new reds are reported.

- Base branches: origin/ui/batch-1222-b34 at c2c59fb38, origin/ui/batch-1222-b34-app at a28438c00 (contains b34).
- Left out: 1604 (ui/u3-allin14-records-1226), 1619 (ui/u3-allin15-chat-1226).
- At start the only new PR was 1605; 1606–1619 appeared during the run (blocks below).

## PR 1605
- Head: 86f8a7b8de8afcdac7e8a2ef33c71c2dc05b955f (ui/allin10-13-finish-1226)
- Base: eb92ed707 (ui/allin10-00-base-1226 = join of 1602 and 1601). Own change: 1 commit, 2 files, +21 −1.
- Proposal: OK
- Change: App/RoamSummaryCelebration.swift:26 cuts both ends of `finishedRouteTrack` with `RoamWalkShareTrim.trim(..., percent: defaultPercent)` before it becomes `CYRoamSummaryPayload.route`. A track that cannot be cut (fewer than 2 points, zero length) gives `[]`, so the card shows `cy.celebration.roam.noroute`.
- Compiles as far as reading tells: Core is compiled into the App target (the file already uses `RoamLiveSessionController` without an import); `trim(_:percent:)` returns `Result?` with `.track: [RoamHistoryPoint]`.
- Places to look:
  - `payload.route` also draws the on-screen route card (App/DesignSystem/CYCelebrationViews.swift:955-975), not only the share picture (:932). The player's own finish screen now shows the trimmed line, too. The commit names only the picture. LIKELY intended; lead decides.
  - The other share path from the finish screen (App/RoamFinishReportView.swift:100 → RoamHistoryShareView) was already trimmed by bb91d1384 (App/RoamHistoryViews.swift:716). With this commit every route that leaves the phone is cut.
- Tests: Tests/ContractChecks/test_finish_picture_trim_1226.py, test_walk_picture_trim_1226.py, test_roam_walk_live_1226.py pass (run). No Swift test covers the payload; CYCelebrationQueueTests do not build a route.
- Conflicts: none with 1588, 1603, 1604 (merge-tree clean).

## PR 1592 with 1596 and 1602 (second reading)
- Heads: 1592 8bcc3aebdd84db8cfa98044259ded7e0764fb4ea (ui/allin9-08-pages-1226), 1596 c3581095f3f364f51dec240bdf03fe6a3ac12a0d (fix/b34-1592-noticket-1226), 1602 e6a53b9fd9fa675643fe46814f34ec6db50412ea (ui/allin9-11-points-1226). Stack: 1592 ⊂ 1596 ⊂ 1602.
- Base: origin/ui/batch-1222-b34 c2c59fb38. Size to 1602: 140+ commits, 143 files, +3943 −831 (1596: one line; 1602: 8 files, +13 −14).
- Proposal: QUESTION (one rule fault, LIKELY; the rest reads clean)
- Faults:
  1. LIKELY — the server's no-ticket reason goes to the page unfiltered. App/CheinDataL04PassportLive.swift:588 `.noTicket(reason: slip.reason)` has no Chinese-page gate, no 80-character limit and no code filter (the refusal three lines above, :575, is gated by `cheinLiveIsChinese`). The page shows it through `L04ServerLine.copy` (CheinUI/Sources/L04Passport/ToolsPages.swift:25), which puts a sentence without Chinese characters on the English page too. Case: the exchange answers `exchanged:false, reason:"NO_STOCK"` (or any English or long text) → CityStampPage print-empty (CityStampPage.swift:572) shows it as the big title on both pages. Smallest repair: `.noTicket(reason: cheinLiveIsChinese ? slip.reason.flatMap { PlayerSafeMessage.display($0) }.flatMap { $0.count <= 80 ? $0 : nil } : nil)`.
- Kit components changed in CheinDesign (all named): CheinComponents (CheinButton inset, CheinRow value under the title at accessibility sizes, CheinChip selected trait), new CheinLargeText.swift (`CheinLargeText.line`, `fieldShape`, `CheinCapsuleInset`), CheinPressStyle (`CheinPressScale`, Reduce Motion dims instead of scaling), CheinToastStack (VoiceOver close action and announcement), CheinFormKit (field label grows, 粘贴 under the value, 44 pt clear button, picker/toggle corners at accessibility sizes, confirm card and info sheet scroll), CheinPaper / CheinPaperKit / CheinPlaySkin / CheinSealKit / CheinPaperParts / CheinPresentation (rows stack, `cheinBarText`, press). Every new symbol they use exists (`CheinFormMetrics.fieldInset`, `CheinRadius.fieldArea`, `CheinRadius.continuous`, `CheinButton.pressedOpacity`, `cheinBarText()`); package is iOS 17 / macOS 14, so `AccessibilityNotification`, `AnyLayout`, `AnyShape`, `onGeometryChange` need no `#if`.
- Callers checked: `CheinTextField`'s `actionBelow` compares `Trailing` with `Optional<CheinFieldAction>`; both callers (L15Account/AddressScreens.swift:548, L18Publish/GameImportScreen.swift:722) build it inside an `if`, so they match. No `CheinPaperRow` caller puts a Spacer, Toggle or full-width view in `trailing`, so moving it under the title at accessibility sizes keeps a sane layout.
- `noTicket` gained a payload: every use is updated (CityStampPage.swift:981, the live adapter :588, the fixture after 1596). No test matches `.noTicket` bare.
- Places to look:
  - CheinUI/Sources/L15Account/ProfileEditScreen.swift:863-866: a home city without an English name stays Chinese on the English page (pinned by ProfileWordsTests.swift:27). It is the server's data, not copy; the lead decides.
  - CheinUI/Sources/CheinDesign/CheinPaper.swift:234-239: the segmented touch target reaches 6 pt above and below through negative padding; inside the horizontal `ScrollView` branch (:183) the scroll view may clip that strip for touches. Not provable by reading.
  - CityStampPage.swift:470-472: the line field is now editable after a stamp was created, and a change drops `stampID`, so the next send creates a second stamp (the commit says this is as in the mini-program).
- Tests: the full Python contract suite was run on c2c59fb38, on 1602 and on eb92ed707 (1602 + 1601): the same 233 failing or erroring tests on all three (the suite is red on the base), no new red. Swift tests not run (no compiler here). New tests to be green: CheinUI L01FrameTests PictureRetryTests, StartTimeTests, RoamTicketsTests; L03RoamLiveTests PlacesLiveTests, WalkCompareTests; L15AccountTests ProfileWordsTests, MemberProfileTests; L16GrowthTests LiveTruthTests, ReportListDueTests, Contract.
- Conflicts: none (merge-tree) with any open PR in this run.

## PR 1603 (second reading)
- Head: e06a80c25599189647ea748fed47bb924cbd777a (ui/games-stuck-1226 and ui/games-base6-1226, same commit)
- Base: f64740570 (head of 1590, contained in origin/ui/batch-1222-b34-app). Size: 1 commit, 4 files, +115 −3.
- Proposal: QUESTION
- What it does: after an ANSWERED refusal (400/403/404/409) of an advanced action, `settleAnswered` (Core/PlayAdvancedRuntime.swift:642) asks the receipt with the same key. A receipt settles the action as done; a 404 with `data.intentNotExecuted` (thrown as `PlayAdvancedNotExecuted`, Core/PlayExperienceService.swift:407-409; the route compare works because `route.query` is cleared) frees the player, re-reads the state and keeps the refusal on screen; anything else keeps the command as before. Without a store only a replay (phase retryable/unknown) asks; with the store every answered refusal asks. MOD commands and checked photos are left out.
- Cases read:
  - Refused, then corrected: the freed player sends a new review with a new key at the read version (covered by testARefusalTheServerNeverRanFreesThePlayer).
  - App closed in between (store): `recoverDurably` still treats the receipt's not-executed answer as no receipt (`try?`), reads the state and offers only the exact replay; the replay's refusal then reaches `settleAnswered`, which retires the stored record before freeing (`retireDurably`). A failed retire keeps the command (returns false → `durableFailure`).
  - Account change while the receipt is read: `checkDurableOwner` throws → false → the old path marks the page stale.
  - `submit` and `l19RetryFork` no longer report "sent" when the refusal was kept (`wasRefused`, App/CheinDataL19GamesLive.swift:276).
- Question for the lead (order of late answers): after a timeout, the exact replay can be answered with a refusal while the ORIGINAL request is still running on the server (for example a 409 for a key in flight). If the receipt read then says `intentNotExecuted`, the player is freed and may send a new action while the original still commits. Whether the server's ledger can say `intentNotExecuted` for a key that is still running is a server fact; the test testAfterATimeoutTheSameKeyIsSentAgainBeforeTheProofCounts assumes it cannot. Core/PlayAdvancedRuntime.swift:642-676. LIKELY safe if the ledger writes the intent before running it.
- Compiles as far as reading tells: `wasRefused` is a public computed property; `PlayAdvancedNotExecuted` is internal and only thrown and caught in Core; the test calls `submit(_:)` (discardable Bool) inside `try`.
- Tests to be green: CoreTests PlayAdvancedDurableRecoveryTests (four new). Python checks that read the changed files (28 files) give the same result on head and base (one import error on both).
- Conflicts: none. 1617 is stacked on it.

## PR 1588 (second reading)
- Head: a5239b2ac5ea83a1381e276cb4f0531f45b3f699 (ui/u2-1226c-deposit-retry)
- Base: 6307543fd (newest merge base, with origin/ui/batch-1222-b34-app). Size: 1 commit, 9 files, +229 −47.
- Proposal: QUESTION
- What it does: the 解散前待处理 deposit rows are built from `{id, depositStatus, amount, retryable}`; 重试退款 (or 核对退款结果 for status 4) posts `{"inviteId": id}` and reads `refundState`: seven known states are said in fixed words, anything else is `.unknown` ("退款结果未确认，正在重新读取") and the rows are read again. Release: the route is `liveInProduction` in Core/ChinaReviewedRouteCapability.swift:1335 and the new body rule (App/AppCompositionRoot+ReviewedRoutes.swift:126-128) admits exactly one positive `inviteId` and only with the refund switch on.
- Cases read: second tap — `refunding != nil` disables every row's button and `retryRefund` returns early (ClubForms.swift:4022); account change — the `token` ticket drops a late answer; signed out → its own line, no reread; refusal → the server's reason (L08LiveMap.server); unknown or URLError other than "cannot have left" → `.unknown` + reread; malformed row without id → the whole read fails (no silent row).
- Questions for the lead:
  1. CheinUI/Sources/L08Clubs/L08AdminBData.swift:319 now uses the row's `id` as the invite id (before: the row's `inviteId`). Only the test comment (ClubSettingsRulesTests.swift:60) says the server's row id IS the invite id. If `dissolution-blockers` sends a deposit record id, the retry names the wrong invite. Check the server.
  2. No double refund request in one view, but after `.unknown` the reread can show the same retryable row and a second tap sends a second retry for the same invite. The body has no idempotency key; whether the server's retry is idempotent per invite decides it.
  3. App/CheinDataL08ClubAdminLive.swift:324 offers the button on `chinaWrites` only, not on `ReleaseMoneyWriteSwitch.refundEnabled`; with the switch off the tap answers "没有发出，请重试" (a dead button). Unchanged by this PR, now visible because the body rule needs the switch. Smallest repair: `let refunds = chinaWrites([...]) && ReleaseMoneyWriteSwitch.refundEnabled`.
  4. `isProgress` counts `unpaid` and `notRequired` as progress (success haptic) though nothing was refunded (L08AdminBData.swift:187-192).
- Compiles as far as reading tells: `L08RefundRetryResult.sent` has no remaining use; `L08DissolveBlocker` title/detail became `CheinCopy` and the fixture and the test are updated; the old `retryDepositRefund` in Core is kept for its tests.
- Tests to be green: CheinUI L08ClubsTests ClubSettingsRulesTests (blockersLeadToTheWorkbench, aDepositRowSaysWhatItIs, anAnswerIsNotARefund); AppUnitTests ReviewedOrientOfficialRouteTests.testDepositRefundRetryIsExactAndFollowsTheRefundSwitch; CoreTests K60CoopDepositContractTests.testDepositRefundReceiptReadsTheServerState. Python checks on the touched routes (17 files): same result on head and base.
- Conflicts: none.
