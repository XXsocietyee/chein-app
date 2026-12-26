# Pre-read 35 — run 2026-12-26 17:03 UTC

First reader only. Verdicts are proposals for the review lead. Nothing compiled. Python contract checks were run where a block says so, on the PR head and on its base, and only new reds are reported.

- Base branches: origin/ui/batch-1222-b34 at c2c59fb38, origin/ui/batch-1222-b34-app at a28438c00 (contains b34).
- Left out: 1604 (ui/u3-allin14-records-1226), 1619 (ui/u3-allin15-chat-1226), 1631 (ui/u3-allin15-wallet-1226), 1632 (ui/u3-set14-1226), 1633 (ui/u3-allin15-discover-1226), 1635 (ui/u3-allin15-inbox-1226), 1637 (ui/u3-allin15-zones-1226), 1638 (qa/1226-app4-tests), 1639 (qa/1226-largest-text).
- At start the only new PR was 1605; 1606–1619 and then 1620–1635 appeared during the run (blocks below). 1629 (head b3029bc29) has no branch on origin any more; it was read as a ui-1 PR on eb92ed707.
- Conflicts: `git merge-tree --write-tree` between every pair of 1588, 1603–1619: none. 1620–1636 were not tested against each other.
- Blocks for 1620–1629, 1634 rest on readings by three helper readers this run started; their faults were checked again here (1621 F1, 1623 F1, 1625, 1628, 1634, the project-file gaps), their questions were not.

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
- Cases read: second tap — `refunding != nil` disables every row's button and `retryRefund` returns early (ClubForms.swift:4023); account change — the `token` ticket drops a late answer; signed out → its own line, no reread; refusal → the server's reason (L08LiveMap.server); unknown or URLError other than "cannot have left" → `.unknown` + reread; malformed row without id → the whole read fails (no silent row).
- Questions for the lead:
  1. CheinUI/Sources/L08Clubs/L08AdminBData.swift:319 now uses the row's `id` as the invite id (before: the row's `inviteId`). Only the test comment (ClubSettingsRulesTests.swift:60) says the server's row id IS the invite id. If `dissolution-blockers` sends a deposit record id, the retry names the wrong invite. Check the server.
  2. No double refund request in one view, but after `.unknown` the reread can show the same retryable row and a second tap sends a second retry for the same invite. The body has no idempotency key; whether the server's retry is idempotent per invite decides it.
  3. App/CheinDataL08ClubAdminLive.swift:324 offers the button on `chinaWrites` only, not on `ReleaseMoneyWriteSwitch.refundEnabled`; with the switch off the tap answers "没有发出，请重试" (a dead button). Unchanged by this PR, now visible because the body rule needs the switch. Smallest repair: `let refunds = chinaWrites([...]) && ReleaseMoneyWriteSwitch.refundEnabled`.
  4. `isProgress` counts `unpaid` and `notRequired` as progress (success haptic) though nothing was refunded (L08AdminBData.swift:187-192).
- Compiles as far as reading tells: `L08RefundRetryResult.sent` has no remaining use; `L08DissolveBlocker` title/detail became `CheinCopy` and the fixture and the test are updated; the old `retryDepositRefund` in Core is kept for its tests.
- Tests to be green: CheinUI L08ClubsTests ClubSettingsRulesTests (blockersLeadToTheWorkbench, aDepositRowSaysWhatItIs, anAnswerIsNotARefund); AppUnitTests ReviewedOrientOfficialRouteTests.testDepositRefundRetryIsExactAndFollowsTheRefundSwitch; CoreTests K60CoopDepositContractTests.testDepositRefundReceiptReadsTheServerState. Python checks on the touched routes (17 files): same result on head and base.
- Conflicts: none.

## PR 1611
- Head: 8cd293c1d0641e50a87dd49e2978d7150e568db0 (ui/allin10-07-growth-1226)
- Base: eb92ed707 (ui/allin10-00-base-1226). Size: 5 commits, 17 files, +489 −55.
- Proposal: FAULT
- Faults:
  1. CERTAIN by reading — a refusal without words is shown as an unknown result. App/CheinDataSafetyLive.swift:335 maps `serverRejected(nil)` to `.failed(message: nil)`, the same value as "never sent" (:336). CheinUI/Sources/L16Growth/ReportPages.swift:1142-1149 (`phase(after:open:)`) turns `.failed(nil)` after an earlier unknown try into "unknown" (提交结果未知 · 再试一次不会重复提交) and keeps the draft. Case: try 1 times out → try 2 is answered HTTP 400 with no `msg` → the page says the result is unknown although the server refused. LIKELY follow-on: Core settled the key on that answer (Core/UGCContentSafetyService.swift, `ledger.settle(content)` right after `settleWrite`), so 再试一次 goes out with a new key, against the page's own promise. Smallest repair: give "never sent" its own value (for example `.notSent` from the `default:` branch at :336) and keep "unknown" in `phase(after:)` only for that; a `serverRejected` always leads to "failed" with the page's own line.
- Other changes read: report text up to 2000 UTF-16 units, sent whole or refused locally (`reportText`, the page blocks over 2000 with 说明最多 2000 字); the case number `data.id` shown after an accepted report (`UGCReportLedger.caseNumber`, per token and target, memory only); the failed reads of 举报记录 / 举报进度 show the server sentence through `CheinSafety.serverSentence` (Chinese only, ≤ 80, no "error"/"exception"); 积分余额 from `api/growth/center` (`liveInProduction`), no column when unread, the column opens points-history; host state `report@unconfirmed` removed together with its page state and code.
- Places to look:
  - Core/UGCContentSafetyService.swift: `"description"` lost its 500-character cut and now sends up to 2000; the 2000 limit is quoted from the server code in a comment only.
  - `reportText` throws `serverRejected("说明最多 2000 字")`, a line written by the app that travels as a server sentence; unreachable from ReportPage (the page blocks first), reachable from other callers of `submitReport`.
  - The ledger and `L16OpenReport` live in memory: after the app is closed, an unknown report starts again with a new key.
- Tests to be green: CoreTests UGCContentSafetyServiceTests, MemberReportProgressC6ReadTests; CheinUI L16GrowthTests LiveTruthTests; Tests/ContractChecks/test_growth_reports_1226.py, test_growth_equal_1226.py, test_growth_live_1226.py.

## PR 1608
- Heads read: afaa4ef7f21584987732c3efa6c82bdd0adfe144, then the six commits up to 3bafd2c10 (ui/allin10-05-journey-1226; fast-forward, +632 −117 in 12 files: report 分享 issues the referral link on the tap, photo viewer over all stop photos, 榜单 with 队伍 and 世界榜 under 更多, settle finish medal and closing line).
- Base: eb92ed707. Size: 1 commit, 6 files, +91 −6.
- Proposal: FAULT
- Faults:
  1. CERTAIN by reading — a refused run's server sentence has no length limit. CheinUI/Sources/L05Journey/L05ServerLine.swift:14 (`chinese(_:)`) passes any text with a Chinese character; `JourneyReportFailure.refused` carries it and JourneyReport.swift shows it as the status title (`refusalCopy`). Case: a 200-character Chinese refusal, or "错误码 E1023: …", is drawn as the page title. Smallest repair: use `CheinSafety.serverSentence` (≤ 80, Chinese, no error words) in `chinese(_:)`, or add `sentence.count <= 80`.
- Still at 3bafd2c10: L05ServerLine.swift:14 unchanged.
- Second part read: `L05SettleRankKind` gained `.teams` and `.world`; its only switch (JourneySettleLive.swift:1269) is updated. `L05SettleRun` now refines the new `L05RankRun` with the same members; `l05OpenReportRank` and `journeyReportShareLink` are protocol requirements with defaults, so samples and test doubles still conform. The referral issue is the same call the settle already makes on a tap; a changed account drops the link.
- Compiles as far as reading tells: `PlayerJourneyProjection.report` already has `case denied(String?)` (Core/JourneyLoopSource.swift:725); `refused` is public and uses internal `L05ServerLine` in its body only.
- Tests to be green: CheinUI L05JourneyTests JourneyReportLiveTests.liveReportRefusalSaysTheServersReason; Tests/ContractChecks/test_allin10_05_journey_1226.py.

## PR 1617
- Head: ed2aecf462861ea2d546b0bfaff8335ca0e9fe74 (ui/games-w6-play-1226)
- Base: 1603's head e06a80c25 (stacked). Own: 1 commit, 6 files, +435. The commit says "not compiled".
- Proposal: QUESTION
- What it adds to the live stop sheet through a new `L19StopTaskData` (CheinUI/Sources/L19Games/L19LivePlayParts.swift): place facts and rules, the question's picture and sound, the answer cost and wait, 换个方式开局, the author's open hints when the help ladder is off, and a 继续 button on a passed stop.
- Names: every type, member and label it calls exists on the base (PlayArrivalService and its phases, PlayRunStartRequest(mode:altStationID:offered:) throws, PlayAltStation.name, NodeNarrationAVPlayer, PlayKitReferenceButton, PlayPlaceFacts, CYSheetHeader, CYPillButton …); every string key it uses exists in Resources. A compile run is still needed.
- Questions for the lead:
  1. Ask in private: App/PlayLiveStopHelp.swift.
  2. CheinUI/Sources/L19Games/L19LivePlay.swift:435: 继续 closes the sheet that already has its close button (:246) — two ways out on one sheet. Other rows of this sheet already close it (:444, :480).
  3. The question's sound plays only on a tap (NodeNarrationAVPlayer); the lead decides whether question audio falls under "no sounds".
- Test gap (CERTAIN): Tests/AppUnitTests/PlayLiveStopRulesTests.swift is not in Questify.xcodeproj/project.pbxproj (App tests are listed one by one there), so it never builds or runs. Repair: add its file reference, build file and AppUnitTests sources entry.
- Tests to be green: AppUnitTests PlayLiveStopRulesTests (once in the target); CheinUI L19GamesTests L19StopStartRefusalTests; Tests/ContractChecks/test_games_w6_play_1226.py.

## PR 1613
- Heads read: 25ee5a91a420ebc572782879dc807939964fbaa8, then up to e071761b6 (ui/allin10-04-links-1226; fast-forward, 3 commits: a team link opens L10 team-detail by `teamId` and waits for sign-in; a shared Christmas city opens journey-xmas-city only for a city of the bundled catalogue, else the list; a shop's `merchantId` share is a link only, not a tap).
- Base: eb92ed707. Size: 9 commits, 11 files, +358 −29.
- Proposal: QUESTION
- What it does: link rows for info-guide, report-list, journey-xmas (also the city share), a shared place (`poiId` or a shop's `merchantId`), `pages/agreement/index?type=cancellation_notice|deregister` → legal deregister (LegalScreen reads `type`), member links with `tab=about|achievements` (L15AMemberProfileData.tab reads it), a shop code → member page on 关于, an invitation code without a door → 首页, `tab=feed` → post-feed, shares Core refuses go through the inbox and wait for the saved sign-in.
- Question: the badge code (commit 8c377539d) is filtered at CheinUI/Sources/CheinApp/CheinAppRoot.swift:226-236 and handed to `L05JourneyFlow`, whose `rootParams` drops it (CheinUI/Sources/L05Journey/Flow.swift:96-101, `default: [:]`). The commit says the page does not read it yet: plumbing with no effect.
- Tests to be green: AppUnitTests MPParityDeepLinkRouteTests; CheinUI CheinAppTests PlayTests.theBadgeWallGetsOnlyABadgeCode, CheinRouteTests CheinPostTimeTests; Tests/ContractChecks/test_links_ui1_1226.py, test_page_params_reach_the_page.py, test_links_native_pages.py.

## PR 1610
- Head: b25035dd5c67582c8074c25bf744ed3617e57be4 (ui/allin10-01-nearby-1226)
- Base: eb92ed707. Size: 2 commits, 7 files, +153 −6.
- Proposal: QUESTION
- What it does: nearby events carry their cover (`picUrl`); a place without a shop shows its gallery (`galleryJson`, at most six) or its cover as hero and 地点相册 (more than one photo); https only; hidden for a shop, for photos whose licence is not confirmed, and for a cover without a credit.
- Question: App/CheinDataL03RoamLiveLive.swift:566 hides the photos only when a COVER has no credit; a gallery without any credit is shown. If credit is required for every shown photo, the repair is `guard node.photoCreditRaw != nil else { return [] }`.
- Compiles as far as reading tells: new fields set in both custom decoders; no memberwise init of RoamEvent / RoamNodeDetail anywhere; `L03LivePlace(photo:)` and `L03LiveGallery` exist.
- Tests to be green: CoreTests RoamContractTests.testEventCoverIsOptionalAndNeverDropsTheRow, testNodePhotosAreOptionalAndNeverFailTheNode; CheinUI L03RoamLiveTests Contract.

## PR 1612
- Heads read: 249076fc31620d70880ef823fb634416c08c8974, then up to 13033772f (ui/allin10-03-passport-1226; fast-forward, 2 commits: 官方活动 now uses `playerGapService.activeOfficialForRoam()`, the read its page decides with; the saved picture keeps the walk's name after a failed re-read).
- Base: eb92ed707. Size: 3 commits, 12 files, +342 −17.
- Proposal: QUESTION
- What it does: the passport's 去走走 cards read `api/official/active-for-roam` (admitted, playerGapOwnerGrant) and `api/preset/route/list` (`liveInProduction`), silent on failure, reset on an account change; the walk's name comes from the server's `zone` (这片街区 is no name); the saved picture leaves out 足迹 when the places were not kept.
- Question: CheinUI/Sources/L04Passport/L04Copy.swift:94 builds the English card line "Open: \(title)" with the server's Chinese event title. It is content, not copy; the lead decides.
- Tests to be green: AppUnitTests RoamPassportServerHistoryHostTests; CoreTests RoamPassportHistoryMergeTests; CheinUI L04PassportTests L04PassportFixtureDataTests; Tests/ContractChecks/test_allin10_passport_1226.py.

## PR 1615
- Head: 701c718c5d7b48b383129293b52ce287ec52c23b (ui/allin10-08-kit-1226)
- Base: eb92ed707. Size: 8 commits, 10 files, +235 −43.
- Proposal: OK
- Changes in CheinDesign: CheinComponents (CheinRow without action is one plain text for VoiceOver), CheinDefaultsKit (`CheinButtonBody` touch target at least 44 pt through `CheinHitArea`, title inset at accessibility sizes), CheinTapButton (`CheinHitArea`), CheinPaper (segmented thumb fades with Reduce Motion; dock title never cut), CheinPlaySkin (`CheinCapsuleInset(base: 16)`), CheinPresentation (tall-sheet dock capped and scrolling at accessibility sizes), CheinToastStack (cancelled touch resumes the timers), CheinFormKit (`CheinFormDockCapModifier` made internal).
- Place to look: CheinDefaultsKit.swift — the 44 pt target of a small button reaches past its frame; two small buttons stacked with less than 44 pt between their middles share a strip where the later one takes the tap.
- Tests: Python checks naming CheinDesign files (32 files) pass on the head; CheinUI CheinAppTests CheinHitAreaTests must be green.

## PR 1616
- Head: 2338bee92aaee0bd08397de338a65c7a2ce80ae3 (ui/allin10-14-rows-1226)
- Base: c2c59fb38 (origin/ui/batch-1222-b34). Size: 2 commits, 10 files, +70 −20.
- Proposal: OK
- What it does: `L15NotInV1` (both false) hides 附近的人位置分享 (privacy page, location sheet, roam map sheet) and AI 对话记录 in every build; the month page offers share only on a sample month with walks; the sms-failed picture state of my-data-copy opens with its refused code (already in Catalog states).
- Place to look: `if L15NotInV1.nearbySharing, …` on a constant false gives "will never be executed" warnings; no warnings-as-errors setting was found.
- Tests: Python checks naming the changed files: same result on head and base (one error on both, test_links_ui1_1226).

## PR 1606
- Head: d093159fef371d3d4e6b1c9f200e605785c4efe9 (ui/u2-1226e-pickup-scan)
- Base: a28438c00 (origin/ui/batch-1222-b34-app). Size: 1 commit, 2 files, +63 −5.
- Proposal: OK
- What it does: 扫码 shows when the device can scan (`isSupported`); the tap asks for the camera (`AVCaptureDevice.requestAccess`), opens the scanner when allowed, else 相机未开启 with 去设置. A second tap while asking is ignored. AVFoundation and UIApplication are under `#if os(iOS)`. NSCameraUsageDescription is set (Config/Base.xcconfig:35).
- Place to look: with access given but `isAvailable` still false (restrictions), `try? controller.startScanning()` (L10PickupTeams.swift:813) shows a scanner that never starts, without a line.
- Tests: Tests/ContractChecks/test_pickup_scan_permission_1226.py and test_one_bar_1224.py pass.

## PR 1618
- Head: 01c5062e31eb32ad0bdf86f2e2b71b1a408f59f2 (fix/core-linux-15-1226)
- Base: c2c59fb38. Size: 4 commits, 11 files (tests only), +105 −12.
- Proposal: OK
- What it does: Core tests compare JSON bodies through a typed `ContractWireJSON` and read `pts` with JSONDecoder; seven tests end in `XCTSkip` on Linux only (`#if os(Linux)`), after asserting the parts Linux can run. Apple runs are unchanged.
- Place to look: the skips hide Linux-only Foundation differences; `ContractWireJSON` tells `true` from `1`, stricter than before.

## PR 1607 and PR 1609
- Heads: 1607 4a2572571a2cd75d47192a145507732c93c3be00 (ui/allin10-12-taps-1226), 1609 ebb73e06e5f33a90fe83f2d930b956a4261fec2a (ui/allin10-11-answers-1226). Base: eb92ed707.
- Size: Python contract checks only (1607: 2 files, +224; 1609: 3 files, +268).
- Proposal: OK — both run green on their heads (10 and 30 tests).

## PR 1614
- Head: b64774de46809a03a428e90c13d1ca13a235039e (docs/testflight-34-1226). Base: c2c59fb38. Size: 4 commits, 5 docs files, +202 −145.
- Proposal: OK — release notes and TestFlight checklist. Claims checked against the tree: version 1.0.0 and build 24 (Config/Base.xcconfig), background location (Config/Info.plist `UIBackgroundModes`), `v1NoPurchase = true` (Core/ReleaseCommerce.swift). No address, key or personal data in the added text. The lead should confirm "one app for China and the US on the same production service".

## PR 1630
- Head: 19c6532ccabc29288df06349e285da26ed101b71 (ci/pictures-and-app-1226). Base: c2c59fb38. Size: 2 commits, 5 files (two workflows, tools/parity/check_blank.py, two Python checks), +392 −9.
- Proposal: QUESTION
- What it does: host-parity-shots stops opening pages at a time budget (Intel 200 of 330 min, macos-26 70 of 100); pages not opened are listed as "not taken: time", get no verdict and do not fail the blank gate; cheinui-compile gives the Intel pack step 150 min and fails a ui/batch-* run that uploaded no simulator app.
- Question: a run that ran out of time now ends green for the pages it never shot (a warning and the summary list them). The lead decides whether that is acceptable for the pinned states.
- Tests: Tests/ContractChecks/test_check_blank_time_budget.py and test_ci_shot_budget_and_sim_app.py pass (12 tests).

## Python checks naming the changed files (1608–1613, on head and on eb92ed707)
- 1608 (13 files) and 1612 (25 files): same failures on head and base (1608: two in test_k40_ada_behaviour; 1612: six in links/roam tests), no new red.
- 1610, 1611, 1613: the run stopped at its 280 s limit before printing; not finished, nothing to report. The PRs' own new checks were not run separately.

## PR 1621
- Head: 304d18597571240817613439fcda145e88651154 (ui/games-w6-score-1226). Base: e06a80c25 (stacked on 1603). Size: 1 commit, 11 files, +263 −33.
- Proposal: FAULT
- Faults:
  1. CERTAIN — the 本轮得分 row after the finish is never drawn. `PlayLiveScoreTool.page` (App/PlayLiveScoreTool.swift:41-50) returns `PlayLiveScoreRow` only for a completed run, and its only caller is the tools sheet (App/PlayLiveTools.swift:68); the finish page asks only for `.xmasCard` and `.lifeTags` (CheinUI/Sources/L19Games/L19FinishRecord.swift:267-268). Case: a scored orienteering run ends → no score row. Smallest repair: `if let scope = model.livePlay?.scope, let score = L19LiveTools.page(scope, .score) { score }` after L19FinishRecord.swift:268.
- Question (LIKELY): `refusedByScoring` (Core/OrientScoreReviewWriter.swift:10-16) counts every `ORIENT_` code as a refusal, `ORIENT_IDEMPOTENCY_CONFLICT` included, and frees the key (the settlement writer also forgets it, Core/OrientScoreSettlementWriter.swift:138), while OrientSessionScoringTests.testConflictAndClosedWindowDoNotEraseOriginalScoreOperation keeps the operation for that code. A conflict after a write that may have landed then reads "not accepted" and a new key can be sent. Repair: leave that code out of the prefix rule.
- Place to look: the bundled XmasHuntCatalog.json correction leaves several routes with no topicId; check how a route without a topic is drawn.
- Tests to be green: XferWave2XmasEntryTests, PlayerJourneyProductionTests, OrientScoreReviewWriterTests, OrientSessionScoringTests. Python checks naming the changed files: no new red (reader's run).

## PR 1622
- Head: 33dc885af57d7fc0d7acd662d2e671f11e0790c8 (ui/games-w6-kits2-1226). Base: e06a80c25. Size: 3 commits, 10 files, +422 −82.
- Proposal: QUESTION
- What it does: countdown survives a locked phone; stopwatch figure hides after 3 s; exact typing hands itself in; ball pushes ◀▲▼▶ and rolls downhill; QR from a photo; an AR interruption is no failure. Names and string keys exist.
- Question (LIKELY): the kit is keyed `.id(nativeKitIdentity)` = `"\(childReset)|\(raw.object != nil)"` (App/NativeR2/Games/NativeGameScreenHost.swift:119) and `.onChange(of: active)` still calls `interrupt()`; if the read after unlocking briefly has no segment, the countdown is rebuilt anyway.
- Place to look: the ball's direction rests on a sign convention (App/PlayKitSensorChallengeView.swift:439); only a device confirms it. Two checks already red on the base pin the line rewritten at App/PlayKitScreen.swift:122 (test_reasoning_feedback_lifecycle, test_playkit_camera_presentation).
- Tests to be green: NativeGameSensorKitTests (six new), PlayKitSensorStageLifecycleTests.testTheBallRollsToTheLowSide. Python: no new red (reader's run).

## PR 1623
- Head: fba49412ea5049ead1838429eb5be2b9d1b96b04 (ui/games-w6-tools-1226). Base: e06a80c25. Size: 2 commits, 10 files, +474 −28.
- Proposal: FAULT
- Faults:
  1. CERTAIN (run) — new red check: Tests/ContractChecks/test_games_play_items_1226.py `test_team_read_runs_on_the_list_not_on_an_empty_row` asserts no `.task` in `PlayTeamBackpackSections`; the new `static func tasks(in:stops:)` called as `Self.tasks(in:` (App/PlayTeamBackpackView.swift:246, :258) matches. No real `.task` modifier was added. Smallest repair: rename the function (for example `questRows`) or make the test look for `.task {` / `.task(id`.
- Questions: the team 体力 sentence `zero.message` is shown verbatim on every page language (App/PlayTeamBackpackView.swift, `zeroSection`; same as the personal backpack App/PlayThemeBackpackView.swift:646) — rule: Chinese page only, ≤ 80; `releaseCue` wrapped as `CheinCopy(zh: cue, en: cue)` (App/PlayLiveTeamTools.swift:142).
  2. CERTAIN — Tests/AppUnitTests/PlayLiveTeamNewsTests.swift is not in Questify.xcodeproj/project.pbxproj, so it never runs. Repair: add it to the AppUnitTests target.
- Tests to be green: L19TeamNoticeTests, PlayLiveTeamNewsTests (once in the target), test_games_w6_tools_1226, test_games_play_items_1226.

## PR 1625
- Head: 0ab8e607ecd6833928b8fab91f6eb460d0274cd2 (ui/games-w6-kits1-1226). Base: e06a80c25. Size: 2 commits, 5 files, +299 −46.
- Proposal: QUESTION (rule)
- Question (LIKELY rule fault): `PlayAdvancedTerminalPanel` adds 关闭 (`playkit.terminal.close`, App/PlayAdvancedView.swift:485) inside sheets that already have the chrome's close (`PlayAdvancedKitSheetChrome`, :299/:313/:350): two ways out of a failed or expired hangman, deduction or album sheet. Repair: drop the panel's close.
- Places to look: `submitBlocked` (App/PlayKitQuestoViews.swift:746) is never set; a COMPLETED challenge with `canRetry` gets the "failed" title (:469), as the native shell does.
- Tests to be green: PlayAdvancedPackRulesTests (7). Python: no new red (reader's run).

## PR 1628
- Head: 2c886201fb20ad391af4acd0a428903afd15c1ce (ui/games-w6-story-1226). Base: e06a80c25. Size: 1 commit, 8 files, +470 −21.
- Proposal: FAULT
- Faults:
  1. CERTAIN — the chapter part is not wired. `PlayLiveChapters` (App/PlayLiveFinish.swift:216-334) and `L19ChapterReadButton` (CheinUI/Sources/L19Games/L19ChapterPage.swift:344) have no caller. The live read still builds chapters with `L19GamesLive.chapters(snapshot, variables:)` (App/CheinDataL19GamesLive.swift:490, 501-520) without `story:`, so the chapter page shows only the short introduction, the new opening rules are not applied and 阅读本章 never shows. Smallest repair: build the chapters at CheinDataL19GamesLive.swift:490 with `PlayLiveChapters.read(snapshot, runtime:)` and mount `L19ChapterReadButton` on the play page. 1634's PlayLiveDataTests.testAChapterOpensOnlyWithAReachedStop pins the old rule and has to follow.
- What works: the finish page lists the open chapters, a 旅程手记 row opens its sheet (close leading), each stop's result from `completionMode`, and the ending narrative row (a failed read keeps the row).
- Places to look: L19FinishRecord.swift:157-162 (journal sheet blank if `livePlay` goes nil while open); PlayLiveFinish.swift:58-63 (`hasRecord` reloads the shared narrative coordinator, which clears the document the record page may show).
- Tests to be green: CheinUI L19ChapterStoryTests, L19PlayChapterTests, L19FinishEndTests. Python: no new red (reader's run).

## PR 1634
- Head: ea5377d3acd18bb8b90b8eb043e9832081d8de59 (ui/games-w6-tests-1226). Base: e06a80c25. Size: 3 commits, 7 files, +1142, tests only ("not compiled").
- Proposal: FAULT
- Faults:
  1. CERTAIN — the five App test files never build or run: Tests/AppUnitTests/PlayLiveBench.swift, PlayLiveDataTests.swift, PlayLiveEndTests.swift, PlayLivePassOnTests.swift, PlayLiveToolsMenuTests.swift are not in Questify.xcodeproj/project.pbxproj (every other file of that folder is). Repair: add them to the AppUnitTests target.
- Names used by the tests exist at the head (reader's check: session setup, recovery, L19 data statics, L19GamesUsage, PlayArrivalService, L19GameKeeper). Whether they pass at run time is not known.
- Must be green once in the target: PlayLiveDataTests, PlayLiveEndTests, PlayLivePassOnTests, PlayLiveToolsMenuTests; CoreTests PlayArrivalAfterLossTests; CheinUI GameKeeperTests. Python: no new red.

## PR 1627
- Head: 782c2c5ddf163d2a09b739dbeeca2025fdad8ea8 (ui/games-w6-music-1226). Base: e06a80c25. Size: 1 commit, 12 files, +153 −337.
- Proposal: OK
- What it does: removes the looping theme and station music (PlayBackgroundMusic.swift → PlaySoundSettings.swift, pbxproj updated in all five places); no Swift file still uses the removed names; nothing new plays sound.
- Place to look: CheinUI/Sources/L19Games/L19Sheets.swift:66, 98 keep a `.music` sheet case with an empty title and `EmptyView()`, and `L19Model.toggleMusic` still says "Playing"; nothing opens `.music` (dead code, no dead button).
- Tests to be green: PlayExperiencePresentationMountTests, PlayFullStoryH3Tests, MPGapG1Tests. Python: no new red.

## PR 1620
- Head: de24db59b6102acd9abd5a0e26872b7441ac97fa (ui/allin10-02-xmas-1226). Base: eb92ed707. Size: 3 commits, 10 files, +245 −21 (mostly Resources/XmasHuntCatalog.json).
- Proposal: QUESTION
- What it does: the bundled Christmas catalogue (10 cities, 17 topics) wins over an online copy that drops or moves a bundled topic; a city tap opens its first (published) topic in the App list and in the CheinUI list.
- Questions (reader, LIKELY): a city with more than one route now skips its city page, so its other topics are unreachable (sh 9921601, hk 9920201/301/401, mo 9920601/701, sz 9921001), and the 继续 row of a paused run on those routes is skipped (CheinUI/Sources/L05Journey/JourneyXmas.swift ~337); confirm against the mini-program. The tap waits for `l05XmasCity` (route list + catalogue, up to 6 s) with nothing on the card and swallows a second tap (JourneyXmas.swift:91-106).
- Place to look: key `xmasHunt.city.footer` now unused.
- Tests to be green: XferWave2XmasEntryTests, PlayerJourneyProductionTests, L05JourneyTests aCityOpensItsFirstPublishedTopic; Python test_xmas_catalogue_1226 and ten more: OK.

## PR 1624
- Head: 368e6236856ba6b1002249409e6b8ea5deb49928 (ui/allin10-10-tests-1226). Base: eb92ed707. Size: 6 CheinUI test files, +862 (SwiftPM targets, picked up without a project entry).
- Proposal: OK — names, fakes and `@testable` access match the head (reader's check). Must be green: HomeAndRoamWave7Tests, NearbyWave7Tests, RecapAndCountsWave7Tests, JourneyWordsWave7Tests, ProfileWordsWave7Tests, LiveMapWave7Tests.

## PR 1626
- Head: c40e57f5fbbd291b41757524866c624787363d8b (ui/allin10-06-account-1226). Base: eb92ed707. Size: 14 files, +313 −32.
- Proposal: QUESTION
- What it does: avatar from the camera (hidden without a camera, camera off → Settings, second tap guarded, picture redrawn before upload), deletion refusals in English, SMS step says the code was not sent, signed-in devices `.limited` state, wording fixes, post-governance times in the app's locale.
- Questions (reader, LIKELY): English governance times now use `Locale("en")` / `en_US` (App/CheinDataL15SettingsLive.swift:749, 801; SettingsPostGovernanceView.swift:61) with the "j" template → "3:05 PM", not HH:mm; the epoch branch still uses the phone's zone. `SignedInDevicesScreen.Phase.limited` is a new visible state with no host state.
- Tests to be green: ProfileWordsTests aRefusedDeletionNamesItsReasonInBothLanguages, aPictureOfAnotherAccountIsRefusedWithItsReason; Python test_account_allin10_1226 and 28 more: OK.

## PR 1629
- Head read: b3029bc29 and then f2cdd531a (the PR head when fetched; branch not on origin). Base: eb92ed707. Size: 13 files, +239 −26, plus 3 files +12 −4.
- Proposal: QUESTION
- What it does: 成为商家 on home, Lv from `L01Live.level`, 发帖 hidden when `communityPostWrite` is false (kept per account), home and passport wait for the saved sign-in (up to 35 s), 附近活动 not read shows 重试, 漫游 keeps its content on a failed read when coming back.
- Questions (reader, LIKELY): Core/SquareService.swift:64 reads `communityPostWrite` with `literalTrue`; a missing flag or `1` hides 发帖 for everybody — confirm the server sends a literal boolean. A skeleton for up to 35 s while sign-in is confirmed.
- Tests to be green: closedWritingKeepsTheTabBarOnPosts, theBandKeepsItsEventsWhenTheyWereNotRead; Python test_allin10_09_home_1226 and 26 more: OK.

## PR 1636
- Head: 467a02dc1208c427dadcc298f5d0b02e79c17b87 (fix/cheinui-tests-34-1226). Base: a28438c00. Size: 1 commit, 5 CheinUI test files, +179 −159.
- Proposal: OK — tests follow the code: L08PostTalkTests serialized (shared `CheinData`), four new sheets listed in CheinLaneStackTests, the L03Map string matches the head, Debug-only bundled covers. Place to look: VideoFileTests drops the check that the original file still holds "+31.2304" (location metadata of the original); the lead decides whether that check should stay in another form.

## Summary (faults first)

| PR | Head read | Base | Proposal | Main item |
|---|---|---|---|---|
| 1611 | 8cd293c1d | eb92ed707 | FAULT | refusal without words shown as 提交结果未知 (ReportPages.swift:1142, CheinDataSafetyLive.swift:335) |
| 1608 | 3bafd2c10 | eb92ed707 | FAULT | refused-run sentence without 80-character limit (L05ServerLine.swift:14) |
| 1621 | 304d18597 | e06a80c25 | FAULT | 本轮得分 row has no caller on the finish page (L19FinishRecord.swift:267) |
| 1623 | fba49412e | e06a80c25 | FAULT | turns test_games_play_items_1226 red; PlayLiveTeamNewsTests not in the project |
| 1628 | 2c886201f | e06a80c25 | FAULT | PlayLiveChapters and L19ChapterReadButton have no caller |
| 1634 | ea5377d3a | e06a80c25 | FAULT | five App test files not in Questify.xcodeproj |
| 1592+1596+1602 | 8bcc3aebd / c3581095f / e6a53b9fd | c2c59fb38 | QUESTION | no-ticket server reason unfiltered (CheinDataL04PassportLive.swift:588) |
| 1603 | e06a80c25 | f64740570 | QUESTION | intentNotExecuted while the original may still run |
| 1588 | a5239b2ac | 6307543fd | QUESTION | row `id` used as invite id; button shown with refund switch off |
| 1617 | ed2aecf46 | e06a80c25 | QUESTION | ask in private (App/PlayLiveStopHelp.swift); test not in project; two ways out |
| 1613 | e071761b6 | eb92ed707 | QUESTION | badge code handed on and dropped (Flow.swift:96) |
| 1610 | b25035dd5 | eb92ed707 | QUESTION | gallery shown without a credit |
| 1612 | 13033772f | eb92ed707 | QUESTION | Chinese event title in the English card line |
| 1622 | 33dc885af | e06a80c25 | QUESTION | countdown may still be rebuilt after unlock |
| 1625 | 0ab8e607e | e06a80c25 | QUESTION | terminal panel adds a second close |
| 1620 | de24db59b | eb92ed707 | QUESTION | other Christmas routes of a city unreachable |
| 1626 | c40e57f5f | eb92ed707 | QUESTION | English times 12-hour, not HH:mm |
| 1629 | f2cdd531a | eb92ed707 | QUESTION | missing flag hides 发帖 for everybody |
| 1630 | 19c6532cc | c2c59fb38 | QUESTION | pages not taken for time pass the gate |
| 1605 | 86f8a7b8d | eb92ed707 | OK | finish picture trimmed |
| 1606 | d093159fe | a28438c00 | OK | — |
| 1607 | 4a2572571 | eb92ed707 | OK | checks only |
| 1609 | ebb73e06e | eb92ed707 | OK | checks only |
| 1614 | b64774de4 | c2c59fb38 | OK | docs |
| 1615 | 701c718c5 | eb92ed707 | OK | kit |
| 1616 | 2338bee92 | c2c59fb38 | OK | — |
| 1618 | 01c5062e3 | c2c59fb38 | OK | Linux-only skips |
| 1624 | 368e62368 | eb92ed707 | OK | tests |
| 1627 | 782c2c5dd | e06a80c25 | OK | music removed |
| 1636 | 467a02dc1 | a28438c00 | OK | tests |

Stacks: 1617, 1621, 1622, 1623, 1625, 1627, 1628, 1634 on 1603; 1605, 1607–1613, 1615, 1620, 1624, 1626, 1629 on eb92ed707 (= 1602 + 1601).
