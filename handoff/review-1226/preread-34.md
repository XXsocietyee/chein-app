# Pre-read of open PRs above 1318 — run 2026-12-26 05:22 UTC

First reader only. Verdicts are proposals for the review lead. Nothing compiled or run: every finding is from reading.

- Base: origin/ui/batch-1222-b32 at 915faa21f. The branches ui/batch-1222-b33 and -b34 do not exist on origin, so every PR below was compared with b32 (all of them grew from b32 at 915faa21f).
- Own-parent PRs: 1322 vs ui/u3-qa522-1225 at 5fd1a0e3e; 1343 vs ui/u3-allin-messages-1226 at efe7695ea; 1348 vs ui/u3-allin-orders-1226 at 1faef9cef (that branch is not an ancestor of 1348; merge-base 257fee6f5); 1350 vs ui/u3-allin-discover-1226 at 80e56f899.
- Left out as told: 1320, 1323, 1324, 1325, 1337, 1347, 1351. Also left out: 1353 (branch qa/1226-session-lifecycle).
- Open-PR file overlaps (by file name, non-handoff): ClubsAdminLive 1352+1357; L08Clubs ClubForms/ClubRest/L08RsKit/ClubMembersGroupTests 1346+1357; Core Social*/IMConversationSafety/SquareCommunityActionAccess + tests + test_u3_allin_locks_1226.py 1319+1343; Resources/Localizable.xcstrings 1326 1327 1329 1335 1339 1345.
- Heads that moved after they were read (each was read once as the task says; the block names the commit that was read): 1326 cbbfc897d → 2d415afdc, 1329 09868e90e → 7cbc29af5, 1331 e259ef166 → 0ec6f98a4, 1334 b4c2560a3 → 3d1db68fe, 1348 01a91d2b0 → ec3e0f972, 1350 b054b8a29 → 154929b9d, 1354 d6d683990 → 708d3b5c9.
- Second round: 31 new PRs 1359–1389 appeared during the run. Left out: 1365, 1380, 1384, 1387 (qa/ branches). Read: the other 27. Stacked PRs (own commits reviewed on top of the contained head): 1360 ⊃ 1357 ⊃ 1346; 1368 ⊃ 1360; 1367 ⊃ 1363; 1369 ⊃ 1356; 1370 ⊃ 1349; 1372 ⊃ 1339; 1373 ⊃ 1326+1335+1345; 1389 ⊃ 1373; 1378 ⊃ 1319; 1381 ⊃ 1343 ⊃ 1319; 1382 ⊃ 1326; 1385 ⊃ 1322; 1388 ⊃ 1354.
- Security or privacy items say only "ask in private" with the file.

## Summary table (faults first)

| PR | Head read | Proposal | Main item |
|---|---|---|---|
| 1382 | c860d9ca2 | FAULT | AppUnitTests do not compile: PlayThemeRecordsPaginationTests.swift:126-130 calls the old runsHere(row); open-stop and clue pictures have no caller |
| 1375 | 012d89521 | FAULT | turns test_native_ui_accessibility_semantics adaptive-review check red; refusal on English page reads as unknown (PlayExperienceView.swift:3142/3161); carries 1329's two faults |
| 1376 | c2586aed4 | FAULT | English page loses 409 price-change line; refused consent/offer read becomes 可能已报名 with a 核对订单 button that cannot succeed |
| 1326 | cbbfc897d | FAULT | pull-to-refresh empties rows before reading (PlayThemeRecordsView.swift:55) |
| 1327 | f1eb965f7 | FAULT | clue drawer close button on the right (PlayInPlayTools.swift:810) |
| 1329 | 09868e90e | FAULT | compass drift line lost !noData (NativeGameSensorKit.swift:635); stopwatch lost VoiceOver hidden label (NativeGameTimedKit.swift:292) |
| 1330 | 06803459b | FAULT | failed consent save after a quiet pause shows no banner; one ask in private |
| 1332 | 612400a28 | FAULT | failed posts re-read after closing composer replaces the list (L01MeLive.swift:172) |
| 1334 | b4c2560a3 | FAULT | guest sees 停止分享我的全部足迹 that can only fail (RecordShareSheet.swift:42/:278) |
| 1341 | 5c5d751f2 | FAULT | unknown-result complaint can be sent twice: 提交投诉 stays enabled (ComplaintPage.swift:439) |
| 1343 | d90d19795 | FAULT | poll vote/end without answer then failed read-back shows red failure (CheinDataL06MessagesLive.swift:734/749/803); one ask in private |
| 1345 | 23fe95f65 | FAULT | .buttonStyle(.borderless) at CityOrientationRunView.swift:785 turns design lint red |
| 1346 | 4f067007b | FAULT | .unknown review unlocks the row, second tap resends (ClubRest.swift:1990) |
| 1348 | 01a91d2b0 | FAULT | refused refund shown as 结果未知 (CheinDataL13OrdersLive.swift:107); head moved, may be fixed at ec3e0f972 |
| 1350 | b054b8a29 | FAULT | failed activity read shows an empty map (CheinDataL02DiscoverLive.swift:175-179, :289-304); shop category id still posted |
| 1355 | 7cbd0c1c4 | FAULT | pull on 这一局还没结束 drops to skeleton then 结算暂未加载 (JourneySettleLive.swift:114/:209) |
| 1357 | 38d5f20a2 | FAULT | badge notice is a fixed sentence, refusal reason lost (CheinDataL08ClubsAdminLive.swift:378); stacked on 1346 |
| 1361 | 71190c22e | FAULT | 用这个模板 opens publish-topic but topicId is filtered out (CheinAppRoot.swift:245) |
| 1362 | 9a8d96917 | FAULT | server English sentence shown unfiltered on English page (FreeExplorationViews.swift:2254) |
| 1373 | 8c3b9ba8d | FAULT | refused audio upload keeps recording and offers Send again, reason never shown (PlayAudioClipSensor.swift:154/160-167) |
| 1374 | 95ad3f15d | FAULT | failed second read replaces refund form (RefundView.swift:409-422); NO_REFUND / manual review drawn as success |
| 1381 | 153d2e5f5 | FAULT | server follow-up sentence on English page (U3ChatLive.swift:1670/1689); fixed 活动通知 title on English pages |
| 1389 | 8ac55ccb1 | FAULT | PlayServerReason lets 120 chars through, rule is 80 (PlayerSafeMessage.swift:9); wrong-answer text unfiltered, pinned by a test |
| 1328 | 48aa21361 | FAULT | L12 and L14 tests pin the server's Chinese sentence on the English page (AllIn1226Tests.swift:242, :268-276); L11 check cannot fail |
| 1319 | 40166737b | QUESTION | refusal(target:) has no caller for follow and chat start |
| 1321 | 3285c7ad3 | QUESTION | late WeChat return now opens 无法打开此页面 |
| 1322 | 0332713c6 | QUESTION | signed-out/401 promo apply says 网络异常，请重试 |
| 1335 | c35b7f9ce | QUESTION | wrong-answer server text on English page; orange icon kept (PlayRetentionLayer.swift:72) |
| 1336 | 6834a10b4 | QUESTION | refused export prepare shows server message on English page; one ask in private |
| 1339 | 3f382f997 | QUESTION | Chinese refusal filter allows 120 chars (ChapterStoryView.swift:1103) |
| 1340 | ebdfe094b | QUESTION | one ask in private; Debug-on-live success feel (Chrome.swift:513) |
| 1344 | 0d0827f7c | QUESTION | off-screen save leaves form, possible double create (AddressScreens.swift:698); +1 phone picker is new behaviour |
| 1349 | 05569d7f3 | QUESTION | tests never run; XCTExpectFailure pins three dead ends |
| 1352 | b6183ff81 | QUESTION | ask in private (Core/ReleaseReviewedRouteAdmission.swift) |
| 1354 | d6d683990 | QUESTION | refusal fallback can invent a reason (GiftScreen.swift:278); channel read-back undoes applied writes |
| 1356 | 1987e5a8c | QUESTION | four commits without tests; doc comment on wrong function; one ask in private |
| 1359 | e8b8cfdcb | QUESTION | one ask in private; late privacy read thrown away (PrivacyScreen.swift:955) |
| 1360 | a58650774 | QUESTION | unconfirmed note hidden on failed refresh (ClubRest.swift:992); reason still dropped |
| 1363 | 79259dde8 | QUESTION | fabu link with clubId drops the club |
| 1364 | 4a90cc8ad | QUESTION | saved note dot lost after opening another customer (OfficeChrome.swift:106) |
| 1366 | 3ac670579 | QUESTION | waitlist refusal without usable sentence shows no line |
| 1368 | 460badce6 | QUESTION | no test for its edge case; inherits 1360 |
| 1369 | 7d61bd602 | QUESTION | comment fix only; 1356's missing tests still missing |
| 1370 | 29ec53894 | QUESTION | slow task without day count: only a disabled 明天再来 |
| 1372 | 8117cdbb6 | QUESTION | ask in private (App/ReviewedPlayerWriteLeases.swift); pictures also load on two unnamed pages |
| 1377 | 72e2f9efa | QUESTION | ask in private (App/PlayerGapViews.swift); new modifier applied nowhere |
| 1378 | 3d35b5783 | QUESTION | old refusal sentence can come back (SquareReportCoordinator.swift:88); 已提交过举报 without an answer |
| 1379 | 03028fec5 | QUESTION | groundwork for a new feature; conflicts with 1374 in OrderLifecycleContracts.swift |
| 1383 | 3123c5422 | QUESTION | ask in private (App/ReviewedPlayerWriteLeases.swift); no location in bodies |
| 1385 | 1fa637965 | QUESTION | seat product state unreachable; ask in private (App/ReviewedProductionRoutes.swift) |
| 1386 | e63f4afe0 | QUESTION | F32 repair unreachable (no SquareRouteMapProvider); nearby-teams read now runs in Release |
| 1388 | f924a90bb | QUESTION | keeps 1354's two items |
| 1331 | e259ef166 | OK | no fault; sheets close in the same update as the new page |
| 1333 | 5575d3c88 | OK | no gate opened |
| 1338 | a237bfc40 | OK | notes only |
| 1342 | d723635c9 | OK | — |
| 1358 | 33c170d6a | OK | — |
| 1367 | 7519809e0 | OK | carries 1363's question |
| 1371 | 3f1a88c77 | OK | text conflict with 1331 in clearCaches; keep both |

Conflicts to merge in order: 1371 vs 1331 (DeletedAccountLocalData.clearCaches); 1379 vs 1374 (OrderLifecycleContracts.swift). Stacks: merge 1346 before 1357/1360/1368; 1356 before 1369; 1363 before 1367; 1319 before 1343/1378/1381.

## PR 1352
- Head: b6183ff8100c3545d1d9b318abdec2205ad2dc50  (branch ui/u2-1226-role-receipts)
- Base: origin/ui/batch-1222-b32 at 915faa21f
- Size: 6 files, +90 −1
- Files: App/CheinDataL08ClubsAdminLive.swift, Core/ClubRoleAssignmentRecovery.swift, Core/ClubRoleRevocationRecovery.swift, Core/ReleaseReviewedRouteAdmission.swift, Tests/CoreTests/ClubRoleOriginalDispatchRestoreTests.swift, Tests/CoreTests/ReleaseReviewedRouteAdmissionTests.swift
- Commits: b6183ff81 Club roles: the receipt reads work in Release, a lost answer settles when the page opens
- Proposal: QUESTION
- Faults / questions:
  1. [LIKELY] ask in private — Core/ReleaseReviewedRouteAdmission.swift
  2. [CERTAIN] App/CheinDataL08ClubsAdminLive.swift:89-91 — no test covers the live adapter. Nothing checks that clubRoles(clubID:activityID:) settles the journal on page open, or that a signed-out or account-changed session does nothing (that is guarded only by canRead in Core). The Core test covers settleUnconfirmed alone. — Smallest repair: none needed to merge. Optional: a host test that opens club-roles with one UNKNOWN entry and checks that assign is offered again.
- Tests that must be green: ClubRoleOriginalDispatchRestoreTests.testOpeningThePageSettlesOnlyWhatTheServerApplied (and the rest of the class); ReleaseReviewedRouteAdmissionTests.testEveryReviewedRoutePassesTheProductionWireGuardInRelease (count 57), testTheClubRoleReceiptsAreAdmittedInRelease, testRowsTheServerServesAreNotMissing; AcceptanceR2GateTests.testTheShippedCompositionSendsTheReleaseReviewedRoutesWithoutTheTestHost (now also sends both receipts with body {}); PrivacyAnalyticsPreferenceTests; Tests/ContractChecks/check_release_routes.py and test_check_release_routes.py (both receipts are in server-routes-master.json:845/848, so rule 2 passes)
- Lead should look at: Core/ReleaseReviewedRouteAdmission.swift (ask in private), Core/ClubRoleAssignmentRecovery.swift:57-68, Core/ClubRoleRevocationRecovery.swift:51-62
- Shared with other PRs: App/CheinDataL08ClubsAdminLive.swift — 1352 and 1357, same function no (1352 changes clubRoles; 1357 changes the badge board notice around line 377)

## PR 1346
- Head: 4f067007be0f388afd25169586efcc775b45fe8a  (branch ui/u2-1226-club-members)
- Base: origin/ui/batch-1222-b32 at 915faa21f
- Size: 4 files, +89 −14
- Files: CheinUI/Sources/L08Clubs/ClubForms.swift, CheinUI/Sources/L08Clubs/ClubRest.swift, CheinUI/Sources/L08Clubs/L08RsKit.swift, CheinUI/Tests/L08ClubsTests/ClubMembersGroupTests.swift (new)
- Commits: b22c03aa2 club-join-requests: rows wait for their review answer, a lost answer is no failure banner; b5a92dc20 club-badges, club-join-requests: Close asks before a typed badge or decline reason is lost; 28e37c2de club-create, club-apply: a step back keeps the live write's answer, no second club or application meanwhile; 4f067007b club-members group: tests for pull-to-refresh refusals and unconfirmed member writes
- Proposal: FAULT (raised from the reader's QUESTION: a CERTAIN item breaks a listed rule)
- Faults / questions:
  1. [CERTAIN] CheinUI/Sources/L08Clubs/ClubRest.swift:1990 — a review that comes back `.unknown` (lost answer) gets only the 结果未确认 toast. Then `sending.subtract(ids)` frees the row, and 拒绝 / 通过 / 全部通过 work on it again. So a second tap sends the same review again although the first may have gone through. L08WriteResult.unknown says "never offer a blind resend" (L08ClubsData.swift:476-477). The lock holds only while the call is out, not after a lost answer. — Smallest repair: on `.unknown`, keep that id in `sending` (or run `await loadLive(quiet: true)` so the list comes from the server) instead of subtracting it.
  2. [CERTAIN] CheinUI/Tests/L08ClubsTests/ClubMembersGroupTests.swift — the new tests pin only the pure helpers (L08JoinReview.showsFailure, L08Refresh.keeps, L08MembersCopy.writeFailed). Nothing covers the `sending` lock (second tap), the `writing` guard in ClubApplyPage.goBack (ClubForms.swift:1697) or ClubCreatePage.goBack (:2525), or Close going through cheinRequestDismiss (L08RsKit.swift:757-759). — Smallest repair: none needed to merge. These are view state the lead can check by reading.
- Checked, no fault: L08WriteResult switch in L08JoinReview is exhaustive (5 cases). L08Refresh, L08LiveFail.unavailable and L08MembersCopy exist at head; CheinCopy is Hashable. The L08RsSheetFrame.close change affects only sheets that carry cheinDirtyGuard: the badge create/grant sheet (ClubRest.swift:978), the decline sheet (:2090) and the ClubDetail sheet stack. Their onClose only nils the sheet binding, which dismiss() also does. L08RsRosterSearch (ClubRest.swift:1496) has no guard, so it keeps onClose. No CheinDesign file changed. No new host state. No contract check names the changed code (test_club_create_page_ready.py and test_club_create_view_wire.py read App/Core only).
- Tests that must be green: CheinUI L08ClubsTests: joinReviewLostAnswerIsNoFailure, pullKeepsThePageOnlyForAConnectionOrServerFailure, memberWriteLostAnswerReadsAsNotConfirmed, and the rest of L08ClubsTests
- Lead should look at: CheinUI/Sources/L08Clubs/ClubRest.swift:1970-1998, ClubRest.swift:2088-2091, CheinUI/Sources/L08Clubs/L08RsKit.swift:709-759, CheinUI/Sources/L08Clubs/ClubForms.swift:1694-1700, ClubForms.swift:1787-1797, ClubForms.swift:2524-2528, ClubForms.swift:2618-2633
- Shared with other PRs: ClubForms.swift, ClubRest.swift, L08RsKit.swift and ClubMembersGroupTests.swift — 1346 and 1357. 1357 is stacked on 1346: all four 1346 commits are ancestors of pr/1357, and the test file is the same blob (b5187b375). Same function: yes for every 1346 hunk (1357 carries them unchanged). 1357 also changes ClubEditPage save (ClubForms.swift ~3445) and ClubBadgesPage load (ClubRest.swift ~895), which 1346 does not touch. Merge 1346 first, or close it in favour of 1357.

## PR 1342
- Head: d723635c9d62ffd1251251bc39aa69739d27fc35  (branch ui/u2-1226-club-detail)
- Base: origin/ui/batch-1222-b32 at 915faa21f
- Size: 3 files, +61 −2
- Files: CheinUI/Sources/L08Clubs/ClubDetail.swift, CheinUI/Sources/L08Clubs/L08LiveClubs.swift, CheinUI/Tests/L08ClubsTests/ClubDetailTests.swift (new)
- Commits: d723635c9 Club page: a join or application without an answer is checked before 加入 is offered again
- Proposal: OK
- Faults / questions:
  none. Checked by reading:
  - The switch over L08ClubActionKind (join, apply, leave) in L08WriteCheck is exhaustive.
  - clubDetail(clubID:) is a fresh `session.clubDetail(id:)` read in the live adapter (App/CheinDataL08ClubsLive.swift:362), not a cache.
  - joinPhase stays 1 and busyKey stays "apply" during the extra read, so a second tap is blocked.
  - A failed read or a "not landed" read keeps `.unknown` and its toast (sayWrite).
  - The L08LiveClub init labels in the test match L08ClubsData.swift:260-262.
  - No other free Test function names collide in L08ClubsTests; no contract check pins the changed lines.
  - Note, no fault: the `.leave` branch of L08WriteCheck (L08LiveClubs.swift:141) is used only by the test. The real 退出 path still has its own inline check (ClubDetail.swift:3243-3247).
- Tests that must be green: CheinUI L08ClubsTests: lostJoinCountsOnlyWhenTheReadShowsAMember, lostApplicationCountsOnlyWhilePending, lostLeaveCountsOnlyWhenTheReadShowsAGuest, roleStateFollowsTheServerFlags; L08ClubsFixtureDataTests (clubAction join/apply)
- Lead should look at: CheinUI/Sources/L08Clubs/ClubDetail.swift:2766-2775, ClubDetail.swift:4028-4034, ClubDetail.swift:3242-3247, CheinUI/Sources/L08Clubs/L08LiveClubs.swift:134-144
- Shared with other PRs: none

## PR 1319
- Head: 40166737b55109a942c0a7b75664079faf375b4f  (branch ui/u3-allin-locks-1226)
- Base: origin/ui/batch-1222-b32 at 915faa21f
- Size: 10 files, +216 −5
- Files: Core/IMConversationSafety.swift, Core/SocialActionContracts.swift, Core/SocialActionCoordinator.swift, Core/SocialActionService.swift, Core/SocialMemberActionFactory.swift, Core/SquareCommunityActionAccess.swift, Tests/ContractChecks/test_u3_allin_locks_1226.py (new), Tests/CoreTests/IMConversationSafetyTests.swift, Tests/CoreTests/SocialMemberActionFactoryTests.swift, Tests/CoreTests/SquareCommunityActionAccessTests.swift
- Commits: f8748c147 a refused follow or chat start no longer locks that member forever; c397a8980 a refused follow, chat, like or comment keeps the server's sentence; 40166737b a refused message report no longer holds the chat's block, hide and report
- Proposal: QUESTION
- Faults / questions:
  1. [CERTAIN] Core/SocialActionCoordinator.swift:203 — `refusal(target:generation:)` has no caller in App or CheinUI/Sources at pr/1319. Only the tests call it. So the server's sentence for a refused follow, chat start, like or comment is kept in Core but no page shows it. The pages still show their own line, although commit c397a8980 says the page gets the sentence. PR 1343, which merges this branch, adds one caller (App/CheinDataCommunityLive.swift:148) for community like/comment only. Follow and chat start get no caller even there. — Smallest repair: none in Core. Either land this together with 1343, or say in the commit that only Core carries the sentence. The member pages (follow / chat start) still need a caller that shows it.
  2. [LIKELY] Core/IMConversationSafety.swift:315 — a report refused with any code inside HTTP 200 (for example 500) is now `.rejected(action, message: failure.message)`. The App sheet shows that message unfiltered (App/IMConversationSafetyViews.swift:173 `serverMessage(message)`, used by MessagingHomeView.swift:141 and NativeChannelMessageConversationHost.swift:190; neither file is excluded in Release). A code-500 text can be a stack or English exception text. Before, it was never shown because it stayed `.outcomeUnknown`. The CheinUI chat path (App/CheinDataL06MessagesLive.swift:690-705) maps `.rejected` to `.failed` and shows no sentence. — Smallest repair: for code 500 and above, pass the message only when it passes the SocialActionRefusal rule (Chinese, at most 80 characters, no exception/error), otherwise nil.
- Checked, no fault:
  - Every `SocialActionWriteFailure.rejected` catch site in App and Core now also takes SocialActionRefusal. That is the coordinator (:193-194) and the release issuer (`isRefusal`). There is no other `as? SocialActionWriteFailure` or `== .rejected` use.
  - A 401 in SquareCommunityActionAccess still throws bare `.rejected` (:148).
  - The refusal sentence is reset with each new Record (prepare).
  - Follow frees the lock only when a fresh profile read shows the state unchanged. A failed read keeps the lock unknown (SocialMemberActionFactory.swift:234-240, 251-261).
  - Start chat frees the lock on the server answer alone. That rests on the server's rollback, which is not in this repo, so LIKELY.
  - The IM switch over IMSafetyAction is exhaustive.
- Tests that must be green: IMConversationSafetyTests.testRefusedReportWithCode500IsRejectedAndFreesTheConversation (and the rest of the class); SocialMemberActionFactoryTests.testRefusedFollowWithUnchangedReadbackFreesLockForANewReview, testRefusedFollowWithChangedReadbackStaysUnknown, testRefusedStartChatFreesLockWithoutConversationRead, testLeaveDuringPreflightSendsNothingAndDuringWriteRetainsUnknown; SquareCommunityActionAccessTests.testRefusalKeepsTheServerSentenceUntilTheNextAnswer, testReceiptDecoding; Tests/ContractChecks/test_u3_allin_locks_1226.py
- Lead should look at: Core/SocialActionCoordinator.swift:185-207, Core/SocialMemberActionFactory.swift:229-262, Core/IMConversationSafety.swift:306-330, App/IMConversationSafetyViews.swift:169-175, Core/SocialActionContracts.swift:121-142
- Shared with other PRs: Core/IMConversationSafety.swift, SocialActionContracts.swift, SocialActionCoordinator.swift, SocialActionService.swift, SocialMemberActionFactory.swift, SquareCommunityActionAccess.swift, Tests/ContractChecks/test_u3_allin_locks_1226.py, Tests/CoreTests/IMConversationSafetyTests.swift, SocialMemberActionFactoryTests.swift, SquareCommunityActionAccessTests.swift — 1319 and 1343. Same function: yes. 1343 merges this branch (194fee524 "Merge ui/u3-allin-locks-1226 into community"), and `git diff pr/1319 pr/1343` shows no change in any of these ten files. 1343 carries the 1319 hunks as they are and adds its work in other files (IMExpanded*, MessageActionCoordinator, MessagingService, App/CheinDataCommunityLive.swift and others). Merge 1319 first, or review the two as one.

## PR 1343
- Head: d90d19795ef172340f5220d1aad1da87e118fadd  (branch ui/u3-allin2-community-1226)
- Base: origin/ui/u3-allin-messages-1226 at efe7695eae (stacked on the messages branch, not on origin/ui/batch-1222-b32 at 915faa21f8)
- Size: 25 files, +498 −20 (vs messages). Of these, 10 files (+216 −5) come from merging PR 1319 (194fee524); 1343's own commits: 15 files, +282 −15
- Files (own): App/CheinDataCommunityLive.swift, App/CheinDataL06MessagesLive.swift, CheinRoute/CheinSafety.swift, L06Messages/{Catalog,ChatLive,ChatPoll,L06MessagesData,PostKit,PostViews,U3ChatLive}.swift, CheinRouteTests/CheinSafetyUnconfirmedTests.swift, L06MessagesTests/{PostRepliesTests,U3ChatLiveTests}.swift, Tests/AppUnitTests/CheinCommunityLiveResultTests.swift, Tests/ContractChecks/test_u3_allin2_community_1226.py
- Files (from the 1319 merge): Core/IMConversationSafety.swift, Core/SocialActionContracts.swift, Core/SocialActionCoordinator.swift, Core/SocialActionService.swift, Core/SocialMemberActionFactory.swift, Core/SquareCommunityActionAccess.swift, Tests/ContractChecks/test_u3_allin_locks_1226.py, Tests/CoreTests/{IMConversationSafety,SocialMemberActionFactory,SquareCommunityActionAccess}Tests.swift
- Commits:
  - f8748c147 locks-1226: refused follow/chat start no longer locks the member (from 1319)
  - c397a8980 locks-1226: refused follow/chat/like/comment keeps the server sentence (from 1319)
  - 40166737b locks-1226: refused message report no longer holds block/hide/report (from 1319)
  - 194fee524 Merge ui/u3-allin-locks-1226 into community
  - 4e0334153 shared failure text shows only a readable Chinese server sentence
  - cec14f3e0 like/comment/reply without an answer not confirmed; refusal keeps its sentence
  - 1055b13ab poll vote/end without an answer not confirmed; poll refusal only when readable
  - 45d455e0a chat link opened signed out offers 登录
  - daa8c5d5c live post on post-detail shows its photos
  - d90d19795 contract test for the community repairs
- Stack facts: git merge-base --is-ancestor pr/1319 pr/1343 = true (pr/1319 head 40166737b is the second parent of merge 194fee524). The messages branch does NOT touch Core/Social*, Core/IMConversationSafety.swift, Core/SquareCommunityActionAccess.swift or their tests (empty diff base...messages on those paths); they enter 1343 only through the 1319 merge and are byte-identical to pr/1319 (git diff pr/1319 pr/1343 on those paths is empty). 1343's own commits after the merge do not change them; they only call the 1319 API (SocialActionCoordinator.refusal(target:generation:)).
- Proposal: FAULT (raised from the reader's QUESTION: a CERTAIN item breaks a listed rule)
- Faults / questions:
  1. [CERTAIN] App/CheinDataL06MessagesLive.swift:734 and :749 (with :803, CheinUI/Sources/L06Messages/U3ChatLive.swift vote/closePoll, ChatLive.swift:302/:317) — vote or end gets no answer (owner phase .unknown), then the read-back owner.refresh fails (network): GroupPollCoordinator.refresh sets phase = .failed and poll = nil, so vote/closePoll return nil and pollNotConfirmed reads .failed, not .unknown → the page shows the red "投票没有成功，请重试"/"投票没有结束，请重试" for a write the server may have applied. The new test uses a fake returning a fixed flag, so it does not cover this. — Smallest repair: in vote/closePoll keep `let lost = owner.visiblePhase == .unknown` right after confirm (before refresh) and have pollNotConfirmed return that remembered value for this message.
  2. [CERTAIN] CheinUI/Sources/L06Messages/PostViews.swift:1537 — comment with no answer: toast "暂时无法确认结果", then loadLive(keepShown: true); if that read fails with .network it toasts "刷新失败，请重试" and replaces the not-confirmed line, so the player sees only a refresh failure. — Smallest repair: on .unconfirmed reread without the keepShown failure toast (or skip the toast when the caller already said not confirmed).
  3. [LIKELY] CheinUI/Sources/L06Messages/PostKit.swift — ask in private.
  4. [CERTAIN, note] CheinUI/Sources/CheinRoute/CheinSafety.swift:118-122 — failureText now shows a server sentence only on the Chinese page and only when it passes serverSentence; every caller of failureText across lanes changes (English page always our own line). Matches the rule; noted because it is shared by all lanes, not only community.
- Tests that must be green: CheinSafetyUnconfirmedTests (onlyAReadableChineseSentenceIsShown), L06LivePostPhotosTests.onlyHTTPSPhotosAreKept, U3ChatLiveTests aVoteOrEndWithoutAnAnswerIsNotConfirmed and the existing poll tests, CheinCommunityLiveResultTests (testOnlyAConfirmedWriteCountsAsDone, testARefusalKeepsTheServersSentence), CoreTests IMConversationSafetyTests / SocialMemberActionFactoryTests / SquareCommunityActionAccessTests (from 1319), Tests/ContractChecks/test_u3_allin2_community_1226.py, test_u3_allin_locks_1226.py, test_u3_post_replies_1224.py, test_event_report_opens_1224.py. Ran (python, on git archive of pr head vs messages head) the 24 contract check files that name the changed files: all pass on both (213 vs 206 passed). Contract checks naming the Core/Social* files: 3 failures (test_social_account_contracts, test_square_report_contracts, test_ugc_1_2_completeness) identical on the messages head, so not caused by 1343. Swift tests not run.
- Lead should look at: App/CheinDataL06MessagesLive.swift:725-751,803; CheinUI/Sources/L06Messages/PostViews.swift:1520-1543; CheinUI/Sources/L06Messages/PostKit.swift:26-41; CheinUI/Sources/CheinRoute/CheinSafety.swift:114-137; CheinUI/Sources/L06Messages/Catalog.swift:286-311 (signed-out chat page: signedIn read only in onAppear, works when 登录 is a push in the lane stack and the page reappears)
- Shared with other PRs: Core/IMConversationSafety.swift, Core/SocialActionContracts.swift, Core/SocialActionCoordinator.swift, Core/SocialActionService.swift, Core/SocialMemberActionFactory.swift, Core/SquareCommunityActionAccess.swift, Tests/ContractChecks/test_u3_allin_locks_1226.py, Tests/CoreTests/{IMConversationSafety,SocialMemberActionFactory,SquareCommunityActionAccess}Tests.swift — 1319 and 1343, same functions yes (identical content, 1343 contains 1319's commits; merge 1319 first or close it into 1343). All files of origin/ui/u3-allin-messages-1226 (its own open PR, if any) also come with 1343.

## PR 1348
- Head: 01a91d2b0b23e3721243408c665246c4026569cb  (branch ui/u3-allin2-orderpages-1226)
- Base: origin/ui/u3-allin-orders-1226 (head 1faef9cef) at 257fee6f5 (git picks it; there are two merge bases: 257fee6f5 and e09a1bebb)
- Size: 16 files, +385 −19 (three-dot vs orders branch; includes the ordercore e09a1bebb content). Own commits after the merge 61b36b553: 14 files, +239 −18
- Files: App/CheinDataL13OrdersLive.swift, L13Orders/{Components,CouponViews,L13Rows}.swift, L14Wallet/{L14Chrome,L14Invoices,L14Rows}.swift, Core/{BundleRefundClient,OrderLifecycleCoordinator,OrderLifecycleProduction}.swift, Tests/AppUnitTests/VerificationPresentationAppTests.swift, Tests/ContractChecks/{test_u3_allin2_orderpages_1226,test_u3_allin_ordercore_1226,test_u3_native_orders_1224}.py, Tests/CoreTests/{BNDRefundProgressModelTests,OrderLifecycleProductionTests}.swift
- Why two merge bases: 1348 was cut from orders-branch commit 257fee6f5. Both branches then merged ordercore e09a1bebb separately: the orders branch as 48e62f59f (05:10:38 UTC), 1348 as 61b36b553 (05:09:44 UTC). The two merges have the same tree (git diff 48e62f59f 61b36b553 is empty). After that the orders branch added 1faef9cef (05:14:03 UTC), after 1348 had done its own merge.
- Orders-branch commits missing from 1348: 48e62f59f (the merge itself; same content as 1348's 61b36b553) and 1faef9cef "fix(orders): a refused refund says so and keeps its reason; only no answer is unknown" (App/CheinDataL13OrdersLive.swift outcome(), Core/OrderLifecycleCoordinator.swift wasRefusedByServer/storedRefusal, L13LiveText.refused, its app and core tests, and the change to test_u3_allin_orders_1226.py). git merge-tree of the orders branch and pr/1348 is clean.
- Commits:
  - 53a1aef2b orders: a refused cancel is read back after the player left the page (send reads a 2xx refusal before the visible check; read-back runs in its own Task)
  - a8aaf8f73 orders: an entry-code refusal shows only a Chinese sentence (L13LiveText.reason)
  - 86c5519f6 orders: pass refund refusal keeps the server sentence (BundleRefundClient msg)
  - 3ded59cb3 orders: coupon-detail live code line moves under the well at AX sizes
  - bc1a97281 wallet: invoice-detail status and timeline times fit at AX sizes, plus a VoiceOver step-state value
  - 01a91d2b0 orders, wallet: large titles get the header trait; L13StatRow stacks at AX sizes
  - 61b36b553 merge of ordercore (e09a1bebb)
- Proposal: FAULT (raised from the reader's QUESTION: a CERTAIN item breaks a listed rule). Note: head moved to ec3e0f972 after this read; the 1374 reader saw item 1 fixed there (orders commit 1faef9cef).
- Faults / questions:
  1. [CERTAIN] App/CheinDataL13OrdersLive.swift:107 — refused refund: the server answers HTTP 200 with code 500, the refund keeps its journal lock (OrderLifecycleCoordinator.swift:311 capturedReservation gives outcomeUnknown), so `Self.unanswered(...)` is true and the page shows .unknown (结果未知) instead of the refusal and its reason. The same happens for a refused cancel whose read-back fails or has changed. This breaks the rule that a refusal is never shown as an unknown result. 53a1aef2b sends more answers down this .response path. On 1348 alone it is still broken; the fix is orders-branch commit 1faef9cef, which 1348 does not have. — Smallest repair: merge or rebase 1348 onto origin/ui/u3-allin-orders-1226 at 1faef9cef (merges clean), or land the orders PR first.
  2. [CERTAIN] Core/BundleRefundClient.swift:145 — commit 86c5519f6 says "a pass owner's refund refusal keeps the server's sentence". The sentence now gets as far as FreeExploreLaunchFailure.response(message:), but BundleRefundProgressModel.swift:118-121 (apply) and :131-133 (refresh) turn every non-unknown failure into `.unavailable` and drop it. No page shows the sentence, and the new test only checks the client error. — Smallest repair: either carry the message into the model phase, run it through a Chinese-only filter like L13LiveText.reason, and show it; or reword the commit and contract check to say the client only keeps it.
- Tests that must be green: OrderLifecycleProductionTests.testRefusedCancelAfterLeavingThePageIsStillReadBackAndFreed, .testRefusedCancelAfterAccountChangeIsNotReadAndKeepsLock, the existing refused-cancel tests (testRefusedCancelWithChangedOrderKeepsLock etc.), and after a merge with the orders branch testRefusedRefundSaysTheServerAnsweredAndTimeoutDoesNot; VerificationPresentationAppTests.testTicketCodeRefusalWithTechnicalTextShowsOurLine, the edited ticket-code refusal test, testOrderRefusalKeepsOnlyAChineseSentence, and (after the merge) testRefusedRefundIsRefusedAndTimeoutIsUnknown; BNDRefundProgressModelTests.testRefusalKeepsTheServerSentence; ContractChecks test_u3_allin2_orderpages_1226.py, test_u3_native_orders_1224.py (line 382 edited to the new entryCode line), test_u3_allin_ordercore_1226.py, test_u3_allin_orders_1226.py (the orders-branch version pins runLifecycle, which 1348 does not touch), test_u3_native_posts_1224.py:191 (L13StatRow: the asserted-absent 'HStack(alignment: .top, spacing: CheinRadius.s) {' is gone, so it stays green)
- Lead should look at: Core/OrderLifecycleProduction.swift:329-331 (2xx refusal now read before check(review, visible:) for every send, payment-parameter and consent sends included), Core/OrderLifecycleProduction.swift:433 (unstructured MainActor Task for the read-back), App/CheinDataL13OrdersLive.swift:107, Core/BundleRefundProgressModel.swift:118, CheinUI/Sources/L13Orders/CouponViews.swift:682, CheinUI/Sources/L14Wallet/L14Rows.swift:413
- Shared with other PRs: the open orders-branch PR (origin/ui/u3-allin-orders-1226; not in the overlap list). App/CheinDataL13OrdersLive.swift: same function no (1348 changes entryCode, 1faef9cef changes runLifecycle and adds outcome). Tests/AppUnitTests/VerificationPresentationAppTests.swift and Tests/CoreTests/OrderLifecycleProductionTests.swift: different test functions. Core/OrderLifecycleCoordinator.swift, Core/OrderLifecycleProduction.swift (releaseRefusedCancel) and test_u3_allin_ordercore_1226.py also come from ordercore PR 1320 (e09a1bebb), the same content on both branches. Ordercore PR 1320 itself is not in the overlap list.

## PR 1350
- Head: b054b8a29b6161143993b65cc645ace1db829584  (branch ui/u3-allin2-square-1226)
- Base: origin/ui/u3-allin-discover-1226 at 80e56f899 (this branch grew from that open PR. The batch base origin/ui/batch-1222-b32 is at 915faa21f.)
- Size: 12 files, +356 −71 (against origin/ui/u3-allin-discover-1226)
- Files: App/CheinDataL02DiscoverLive.swift, App/CheinDataL02DiscoverSocialLive.swift, L02Discover/HomeFeed.swift, L02Discover/L02DiscoverData.swift, L02Discover/L02DiscoverSocialData.swift, L02Discover/Search.swift, L02Discover/Session.swift, L02Discover/Square.swift, L02Discover/U3DiscoverLiveSample.swift, CheinUI/Tests/L02DiscoverTests/L02SearchMapLiveTests.swift, Tests/ContractChecks/test_u3_allin2_square_1226.py (new), Tests/ContractChecks/test_u3_allin_discover_1226.py
- Commits:
  - c4191d6d6 Square: a live post goes to post-detail, no "not available" left
  - 5a6280a25 Home-feed: 创建俱乐部 follows the club-hosting gate
  - 911ed95c1 Home-feed: 季节限定 ends after its last printed day
  - 3882711d3 Search-map: server 品类 names, shop 品类 only filters shops
  - c24b8b9d2 Search: a live keyword or category search keeps the filters
  - b054b8a29 Discover tests: square hand-over keeps the frame
- Proposal: FAULT (raised from the reader's QUESTION: a CERTAIN item breaks a listed rule)
- Faults / questions:
  1. [CERTAIN] App/CheinDataL02DiscoverLive.swift:175-179 with :289-304 — failed read on the new `.missing` path. When the picked 品类 name is not on the server, `withActivities(nodes: nil)` turns an activity-list failure into `activityFailure = .unavailable` with `nodeFailure` nil. The guard `activityFailure != nil && nodeFailure != nil` then does not fire, so a failed read is shown as an empty map instead of the error state or 刷新失败，请重试. (Before this PR, that path sent no activity read, so it could not fail.) The `.id` path has the same gap when the shop read returns no nodes. — Smallest repair: in l02SearchMap return `.failed` when `result.activityFailure != nil && (result.nodeFailure != nil || result.nodes.isEmpty)`, or at least when `nodes == nil`.
  2. [CERTAIN] App/CheinDataL02DiscoverLive.swift:173 — the `.id` path still sends the merchant 品类 id into the activities' `category_id`. It calls `reader.citySearch` with `shopCategoryID`, and SearchMapService.citySearch always also posts api/activity/list with `category_id` = that merchant id (SearchMapService.swift:63 and listFields :183). The result is dropped, and `withActivities` then sends a third request. The commit says the id "never goes into the activities' category_id", but on the wire it still does. — Smallest repair: read the shops with `reader.cityNodes(...)` (in SearchMapReading, :35), wrapping its error as nodeFailure. Note that cityNodes checks manualMapApprovalRevision, so the lead should confirm that gate is acceptable.
  3. [LIKELY] CheinUI/Sources/L02Discover/Search.swift:1427-1433 and :1498 — live, the 品类 row of 商家发现 is hidden while the server list loads, when the read fails, and when the list is empty. A failed `l02MapCategories` read shows no message and offers no retry. This follows the no-dead-button rule, but a failed read is silent. — Smallest repair: none required, or say 刷新失败，请重试 on `.failed`. Lead to decide.
  4. [LIKELY] CheinUI/Sources/L02Discover/Search.swift:1789 — on the English page, a server 品类 name that `categoryEnglish` and `L02ProtoEnglish.pair` do not know is drawn as Chinese (`L02Live.copy(name).l02(.en)` falls back to the zh text). The sample names (咖啡茶饮, 文创杂货, 酒馆小酌, 烘焙甜品, 花店) are not in categoryEnglish. This is server data, not copy. — Smallest repair: none if server names are accepted as data. Otherwise add the type=MERCHANT names to the English pair.
  5. [LIKELY] CheinUI/Tests/L02DiscoverTests/L02SearchMapLiveTests.swift:413 — `#expect(session.stack[0].id != "square")` would also pass if replaceFrame wrote a wrong id. — Smallest repair: `#expect(session.stack[0].id == "post-detail")`.
- Checked and holding:
  - All new names exist with matching labels: CityNodeSearchResults init (activities, nodes, activityFailure, nodeFailure, activityPage), SearchMapActivityPage.rows, SearchMapFailure.unavailable, `APIError == .unauthorized` (Equatable), reader.cityActivityPage(_:page:), L15SettingsLive.clubHostingOpen (static, main actor, called from the MainActor class), SquarePost.generation `.legacySquare`, DiscoveryCategory, L02LiveCategory, L02Live.copy, CheinCopy.l02.
  - The protocol gains `l02ClubHostingOpen` and `l02MapCategories`. Both have defaults in the public extension, both live conformers implement them (L02DiscoverLive, U3DiscoverLiveSample, which is DEBUG-only), and there are no test fakes of L02DiscoverData.
  - Square hand-over: the frame keeps its token. Catalog.screen sends "post-detail" to CheinRoutedPage the same way SavedNotify.openPost already does. post-detail reads `generation == "legacy"` (L06 PostViews.swift:722, :1334, :1622). Every `notLiveYet` call removed is unreachable live, because livePost is no longer set. Report and block now say 操作失败，请稍后重试 instead of "not available yet".
  - Live search keeps the filter: the results query takes only date, price and sort from session.filter (L02Live.query), so map-only fields (品类, 标签, 角色) are not sent, though `isNarrow` and the filter chip can still show them if the map sheet set them in the same L02Session.
  - Contract checks: I ran the 234 checks under Tests/ContractChecks that read L02 files, on exports of pr/1350 and of origin/ui/u3-allin-discover-1226. Results are identical apart from timeouts, which I reran and which pass. test_u3_allin2_square_1226.py passes 13/13 and test_u3_allin_discover_1226.py 16/16. check_duplicate_members, check_expect_traps, check_missing_names, check_missing_return and check_module_imports pass.
  - No CheinDesign, game HTML, colour, sound, server address or personal data changes. No new page states, so host-states.txt is not affected.
- Tests that must be green: L02DiscoverTests.U3Allin2Square1226Tests (seasonIsShownOnItsLastPrintedDay, replaceFrameKeepsTheTokenAndTheDepth, seasonIsGoneTheDayAfter), the rest of L02DiscoverTests (L02SearchMapLiveTests); Tests/ContractChecks/test_u3_allin2_square_1226.py, test_u3_allin_discover_1226.py, check_duplicate_members.py, check_missing_names.py, check_module_imports.py
- Lead should look at: App/CheinDataL02DiscoverLive.swift:165-180, App/CheinDataL02DiscoverLive.swift:289-304, Core/SearchMapService.swift:60-68, CheinUI/Sources/L02Discover/Square.swift:410-418 (when square is the lane root, stack count 1, check that post-detail still has a way out through CheinRoutedPage), CheinUI/Sources/L02Discover/L02DiscoverSocialFixtureData.swift (the DEBUG fixture world now hands square to post-detail, which reads the L06 provider), CheinUI/Sources/L02Discover/Search.swift:1427, :1789, HomeFeed.swift:527 (季节限定 is hard-dated to 2026-12-26 and gone live from 2026-12-27)
- Shared with other PRs: the parent open PR (branch ui/u3-allin-discover-1226) also changes Square.swift, Search.swift, HomeFeed.swift, Session.swift, L02DiscoverData.swift, L02SearchMapLiveTests.swift and test_u3_allin_discover_1226.py. Square.swift: same functions, yes (1350 removes the reply/delete `notLiveYet` guards the parent added and rewrites the parent's contract test for them). The others: different functions, since 1350 appends new members. CheinDataL02DiscoverLive.swift is changed only by 1350. No file is shared with PR 1328.

## PR 1321
- Head: 3285c7ad33b222be905a834cbf691aea05f4e0b7  (branch ui/u3-allin-links-1226)
- Base: origin/ui/batch-1222-b32 at 915faa21f
- Size: 3 files, +119 −2
- Files: App/DeepLinkSafetyIntake.swift, Tests/AppUnitTests/WP08ReceiveNativeURLAuditTests.swift, Tests/ContractChecks/test_u3_allin_links_1226.py (new)
- Commits: 6f774a62d payment returns reach the payment drivers; 7761b82fb a closed chein link says so instead of doing nothing; 3285c7ad3 spell the expected intent in the closed-link test
- Proposal: QUESTION
- Faults / questions:
  1. [CERTAIN] App/DeepLinkSafetyIntake.swift:14 with App/AppSession.swift:7072-7077 — case "coming back": a `wx<AppID>://pay/…` return when no WeChat payment is waiting any more (the adapter timed out, the page was left, or a stale return after relaunch). Every `wx…` URL is now handed on without a check. Then WeChatSDKPaymentAdapter.acceptsURL is false (no pending attempt, Core/WeChatSDKPaymentAdapter.swift:106-109), the auth adapter is also false, and AppUniversalLinkRouter.route returns nil for a non-https scheme (Core/AppUniversalLinkRouter.swift:46). So the player gets 无法打开此页面 on top of the pay step. Before, this was silent. Alipay is handed on only while its adapter waits, so a late Alipay return stays silent. The two providers now behave differently. The new Swift test calls only consumeDeepLinkSafetyAudit, not receiveNativeURL, so it does not see this. — Smallest repair: hand a closed-segment `wx…` URL on only while `nativeWeChatPaymentAdapter.acceptsURL(url)` (or the auth adapter) accepts it, the same rule as Alipay; otherwise keep the old inert path. Non-closed `wx…` URLs already went on before.
- Checked, no fault:
  - The closed chein branch (:44-49) is reached only when the link is closed, because a non-closed chein link returns false at :20-22. It shows .routeError(.unsupported) and never navigates.
  - The QA-163 display-only withdrawal link still goes to receiveCheinURL.
  - "weixin://wap/pay", javascript: and file: still pass testPaymentAndPasswordRoutesDoNotNavigate and testUnsafeSchemeIsInertNoNavigation: "weixin" does not start with "wx", and Alipay is not waiting.
  - AlipaySDKPaymentAdapter.acceptsURL is pure (Core/AlipaySDKPaymentAdapter.swift:103-106).
  - NativeEntryIntent is Equatable. CheinDeepLink.isPlayerScheme takes String?.
  - The contract check's one-line order assumption holds at AppSession.swift:7072.
  - No other test or contract check names this file.
- Tests that must be green: WP08ReceiveNativeURLAuditTests (testProviderReturnsReachThePaymentDrivers, testClosedCheinLinkSaysSoAndOpensNothingClosed, testPaymentAndPasswordRoutesDoNotNavigate, testUnsafeSchemeIsInertNoNavigation, testCheinLinkStillRecordsPendingWithoutOpeningPayment); DeepLinkAndUniversalLinkSafetyAuditTests; WP08DeepLinkAuditCoverageTests; Tests/ContractChecks/test_u3_allin_links_1226.py
- Lead should look at: App/DeepLinkSafetyIntake.swift:8-52, App/DeepLinkSafetyIntake.swift:56-63, App/AppSession.swift:7071-7078, Core/WeChatSDKPaymentAdapter.swift:106-109
- Shared with other PRs: none

## PR 1322
- Head: 0332713c671e84d71eb34383219c9f7456d45c6e  (branch ui/u3-allin-themecheckout-1226)
- Base: origin/ui/u3-qa522-1225 at 5fd1a0e3e (the parent head is an ancestor; there is one merge base)
- Size: 4 files, +181 −25
- Files: App/TopicPurchaseCheckoutView.swift, Core/TopicPurchaseCheckout.swift, Tests/ContractChecks/test_u3_allin_themecheckout_1226.py (new), Tests/CoreTests/TopicPurchaseCheckoutTests.swift
- Commits:
  - bdab6c5cb Theme checkout: a promo code without an answer is never called invalid
  - d6eb076f1 Theme checkout: an accepted promo code outlasts the way back to the tickets
  - 386f0cb99 Theme checkout: a server refusal reaches the player only as a short Chinese sentence
  - baa855c85 Theme checkout: ticket rows and the name field stack at the largest text
  - 0332713c6 Contract check: theme checkout all-in 1226
- Proposal: QUESTION
- Faults / questions:
  1. [LIKELY] App/TopicPurchaseCheckoutView.swift:595-598 — signed-out or invalid token: the loadQuote closure (App/SessionTopicSelfPlayView.swift:20-21) throws TopicPurchaseQuoteFailure.failed when there is no valid token. HTTP 401 also gives .failed (Core/TopicPurchaseCheckout.swift:603). The new catch-all then says 网络异常，请重试 / "No connection. Try again", which is wrong for a signed-out player. An envelope code 401 becomes .refused(nil), which shows promoInvalid ("invalid code"). Before the PR, both cases said "invalid". I did not check whether a signed-out player can reach the order screen. — Smallest repair: give the no-token / 401 case its own sign-in line, or confirm the order screen cannot be reached without a token.
  2. [LIKELY] App/TopicPurchaseCheckoutView.swift:598 — no answer to a promo apply: the copy is 网络异常，请重试 (taken from index.js). The brief's line for a failed pull is 刷新失败，请重试. A promo apply is a quote read, so the lead should decide which line applies. The catch-all also catches CancellationError (sheet left while the apply runs). The note then gets cleared by the next refreshQuote(promo: nil) at :562-565, so it is not left stale. — Smallest repair: none if the lead accepts the index.js copy; otherwise use 刷新失败，请重试.
- Checked and fine: playerRefusal (Core/TopicPurchaseCheckout.swift:324-334) now needs Han characters, at most 80 characters, and no exception/error. Its callers are the quote client (:608), present() (:290, :293), promoRefusal (view :601-606, shows the reason only on a Chinese page through PlayCloseCopy.text) and App/RegistrationSheetView.swift:1904 (event sign-up). The change only removes sentences, so no caller loses a fallback. The no-answer path keeps promoDraft, so the code can be tried again. The accepted code is quoted again on every return (.task :231). The trim happens in TopicPurchaseQuoteRequest, so the untrimmed promoDraft is fine. Contract checks I ran from a git-archive copy pass: test_u3_allin_themecheckout_1226.py, test_u3_ticket_checkout_1224.py, test_u3_checkout_result.py. I ran every ContractChecks file that names TopicPurchaseCheckout on the PR and on its parent: none goes from green to red.
- Tests that must be green: TopicPurchaseCheckoutTests.testPlayerRefusalKeepsOnlyAShortChineseSentence, .testQuoteRefusedByTheServerKeepsItsSentence, .testQuoteRefusalWithAFieldNameHasNoSentence, .testQuoteWithoutAnAnswerIsNotARefusal, and the existing assertions at TopicPurchaseCheckoutTests.swift:177-178; ContractChecks test_u3_allin_themecheckout_1226.py, test_u3_ticket_checkout_1224.py, test_u3_checkout_result.py:142 (RegistrationSheetView caller of playerRefusal)
- Lead should look at: App/TopicPurchaseCheckoutView.swift:231, :559-565, :586-599, :601-606; Core/TopicPurchaseCheckout.swift:324-334; App/RegistrationSheetView.swift:1904 (its behaviour changes because playerRefusal is stricter; the file itself is not changed)
- Shared with other PRs: App/TopicPurchaseCheckoutView.swift is also changed by the parent PR on origin/ui/u3-qa522-1225 (payIsFree, about line 85). Same function: no. No other open PR in the list touches these files.

## PR 1328
- Head: 48aa21361720597b7ee98e6a568ec89568699cc2  (branch ui/u3-allin-tests-1226)
- Base: origin/ui/batch-1222-b32 at 915faa21f
- Size: 4 files, +1430 −0
- Files: CheinUI/Tests/L02DiscoverTests/AllIn1226Tests.swift, CheinUI/Tests/L11CheckoutTests/AllIn1226Tests.swift, CheinUI/Tests/L12PassesTests/AllIn1226Tests.swift, CheinUI/Tests/L14WalletTests/AllIn1226Tests.swift
- Commits:
  - 9d917bff9 L02 tests: live rows, filter request, navigation, inbox, recent cities
  - f3d3a992f L11 tests: pull answers, host cancel refusal, checkout closed, ticket and participant choice
  - d40ac9a7c L12 tests: navigation, record states, prices, shop notices, owned pass not sold, refusal sentence
  - 48aa21361 L14 tests: load outcomes, one request per tap, unknown never resent, refusal lines, navigation
- Proposal: FAULT (raised from the reader's QUESTION: a CERTAIN item breaks a listed rule)
- Faults / questions:
  1. [CERTAIN] CheinUI/Tests/L12PassesTests/AllIn1226Tests.swift:242 — refusalKeepsTheServerSentence asserts `L12Live.copy(reason).text(.en) == reason`, i.e. it pins the server's Chinese refusal sentence on the English page (GiftScreen.swift:276 shows `L12Live.copy(reason)`, en = zh). This locks in a breach of "a server sentence only on the Chinese page, in Chinese, at most 80 characters" (no length or code guard either); a later fix to the rule would turn this test red. — Smallest repair: drop the `.en` expectation (or expect our own line on .en) and leave a note that the source still needs the L02Reason-style guard.
  2. [CERTAIN] CheinUI/Tests/L14WalletTests/AllIn1226Tests.swift:268-276 — invoiceDetailReadsOnlyItsIDAndKeepsTheServerReason loops `for lang in [.zh, .en]` and expects the server reject sentence word for word on the English page too (source L14Live.swift `reason: value.reason.map { CheinCopy(zh: $0, en: $0) }`). Same rule conflict as item 1. — Smallest repair: loop over `.zh` only; for `.en` expect our own line or no reason.
  3. [CERTAIN] CheinUI/Tests/L11CheckoutTests/AllIn1226Tests.swift:43 — `data.activityIDs == [...]` only checks the test's own fake recording its calls; it cannot fail on any production fault. The real assertion in that test is `L11LiveDetailPage.pulled`, which is fine. — Smallest repair: drop the line, or drive the actual pull (`pullRefresh`) instead.
  4. [LIKELY] CheinUI/Tests/L12PassesTests/AllIn1226Tests.swift:176 and :198 — ownedPassIsShownButNotSold and scriptedParticipationStatesAnswerAsTheirPicture read `L12LiveSampleData` (DEBUG script in L12LiveSample.swift), not the app's live adapter. They pin the CheinHost picture script, not the "owned pass not sold" fault in the live path. Only the `L12PassTile.shows` and `passesSoldOnIOS` lines check production code. — Smallest repair: reword the doc comments to say they pin the scripted picture, or add a test against the real owned-only mapping.
  5. [LIKELY] CheinUI/Tests/L12PassesTests/AllIn1226Tests.swift:59 — supportCallThatCannotDialCopiesTheNumber calls `supportCallFailed`, which writes the support number to the real system pasteboard (UIPasteboard / NSPasteboard) on the machine running the tests. This is a side effect, not a wrong result. — Smallest repair: none needed for correctness; note it.
- Checks done:
  - Every name and label the four files call exists at pr/1328 with the matching signature and optionality. Read: L02Live.feedCard/upcoming/topic/event/result/query, L02LiveCard/L02LiveEvent/L02LiveResult/L02LiveSearchQuery inits, L02Filter.summary/isNarrow, L02Session open/pop/replaceState/removeNotice/markRead, L02Notice memberwise, L02MCRecent (MainActor), L02Format.social, L02TopicList.listPrice; L11CheckoutData (the fake implements every requirement without a default), L11LiveActivity/L11LiveTicket inits, L11LiveDetailPage.pulled, L11LivePhase.stateWord, L11LiveIDs.walletParams, L11LiveHostCancelWords, L11Official, L11Store members, L11Dest; L12Session, L12Destination, L12ShareAction, L12Live.record/product/theme/copy, L12PassShopNotice/L12PassShop.Phase/sample, L12PassTile.shows, L12LiveSample (DEBUG, the tests that use it sit under `#if DEBUG`), L12PassesFixtureDataTests.doc (DEBUG); L14WalletData (the fake implements all 9 requirements), L14Session init(data:), liveLoad/livePull/retryPage/confirmApply/confirmEdit/refreshPending/loadOlderWithdrawals/go/back, L14StateBox.failed/signedOut, all 14 L14Copy names.
  - I traced each expectation against the source (fixtures a1/a2/a3, maxPerOrder 5, duo seats 2, L14 liveApply/liveSaveTitle/liveRecheck/liveCancel/l14LoadMoreWithdrawals, CheinRoutePrice default market nil). I found no expectation that would fail at head.
  - Actor isolation: every test touching main-actor types (CheinData, L02MCRecent, L12PassShop, L12LiveSample, L14WalletData fakes) is a MainActor test or suite. The global state (CheinData.reset/register in L11, L02MCRecent.cities, L12LiveSample.data) is changed only in synchronous stretches or in the serialized L12 suite. No other test in those targets uses L02MCRecent or L12LiveSample, and the existing L11 LiveDetail.swift reset is the same pattern. The test targets build in Swift 5 language mode (Package.swift).
  - Each struct named AllIn1226Tests sits in its own test target, so there is no name clash. No `allIn1226` names exist at base.
  - check_duplicate_members, check_expect_traps, check_missing_names, check_missing_return and check_module_imports all pass on an export of pr/1328.
  - The tests also hold against PR 1350's L02 source changes: L02Live.query only gains the date swap, and the other tested helpers are unchanged.
  - The company name and tax number in the L14 fakes are the existing sample values already in L14Model.swift, L14Invoices.swift and L14LiveSample.swift at base. Test URLs are https://x/... and img.example.invalid.
- Tests that must be green: L02DiscoverTests.AllIn1226Tests (13 tests), L11CheckoutTests allIn1226* (13 free tests), L12PassesTests.L12AllIn1226Tests (14 tests), L14WalletTests.AllIn1226Tests (15 tests); check_duplicate_members.py, check_expect_traps.py, check_missing_names.py, check_missing_return.py, check_module_imports.py
- Lead should look at: CheinUI/Tests/L12PassesTests/AllIn1226Tests.swift:235-251, CheinUI/Tests/L14WalletTests/AllIn1226Tests.swift:266-278, CheinUI/Sources/L12Passes/GiftScreen.swift:275-278, CheinUI/Sources/L14Wallet/L14Live.swift (l14Invoice, `reason:`), CheinUI/Tests/L11CheckoutTests/AllIn1226Tests.swift:28-46
- Shared with other PRs: none (the 4 new files are touched by no other PR. PR 1350 changes L02 sources these tests read, but none of the tested functions change behaviour.)

## PR 1326
- Head: cbbfc897dc8510a4ca88db078f99eec8526064ba  (branch ui/games-play-items-1226)
- Base: origin/ui/batch-1222-b32 at 915faa21f
- Size: 11 files, +742 −298
- Files: App/MPGap/PlayRoam/ObjectCardCategoryAndRenameSheets.swift, App/PlayAudioClipView.swift, App/PlayPreferenceViews.swift, App/PlayRuntimeGapViews.swift, App/PlayTeamBackpackView.swift, App/PlayThemeBackpackView.swift, App/PlayThemePresentation.swift, App/PlayThemeRecordsView.swift, Resources/Localizable.xcstrings, Tests/AppUnitTests/PlayThemeRecordsPaginationTests.swift, Tests/ContractChecks/test_games_play_items_1226.py
- Commits:
  - a60fa57c7 Play items: reasons in the reader's language, no silent action, rename sheet at the largest text
  - d2549d707 Play items: team backpack read, dead controls, retries, replay outcome, plain copy
  - cbbfc897d Play items: an open exchange sheet keeps its snapshot after a failed read
- Proposal: FAULT
- Faults / questions:
  1. [CERTAIN] App/PlayThemeRecordsView.swift:55 — the new `.refreshable { await model.open() }`: `PlayThemeRecordsCoordinator.open()` (Core/PlayThemeRecords.swift:207) clears `rows` before it reads. A failed pull therefore empties the records list and shows the history-failed line. The rule is that a failed pull keeps the page and says 刷新失败，请重试. — Smallest repair: add a refresh that reads the first page and swaps `rows` only when the read succeeds; on failure keep the rows and show 刷新失败，请重试.
  2. [LIKELY] App/PlayTeamBackpackView.swift:19-25 — `PlayTeamBackpackPage.reload` writes `.failed` over a loaded TEAM snapshot unless the trade sheet is open. This runs on pull-to-refresh (`reloadAll`, PlayThemeBackpackView.swift:132) and on coming back to the app (scenePhase). After a failed pull the team rows disappear, `team.active` turns false and the personal projection comes back. — Smallest repair: when `.loaded` is already shown, keep it on a failed read and show an inline 刷新失败，请重试.
  3. [LIKELY] App/PlayTeamBackpackView.swift:520-522 — after a failed re-read with rows still on screen, the inline error says play.teamBackpack.failed (团队背包加载失败) and not 刷新失败，请重试. — Smallest repair: use the refresh-failed key in the `hasRows` branch.
  4. [LIKELY] App/PlayThemeBackpackView.swift:393-397 — `syncLiveGameplay` sets `liveTasks = .failed` (任务加载失败 + Retry) whenever `themeState()` returns nil. That includes having no runtime binding or no client (signed out, or no valid token), and a server refusal (`response.ok == false`). In the first two cases the Retry can never succeed; a refusal loses its reason. — Smallest repair: when `runtimeGap?.client()` is nil, show the old "not available" state instead of a retry.
  5. [LIKELY] App/PlayTeamBackpackView.swift:57 with :19 — during a trade preview that comes back `.stale`, the sheet's `reload` closure returns `page.read`. After a failed read that is still the old held snapshot (kept because the sheet is open). The preview is sent again on the stale basis and ends on playTeam.trade.stale, not on a read-failure line. — Smallest repair: have `reload` return nil when `PlayTeamBackpackRead.read` failed.
- Localizable.xcstrings keys this PR adds or changes: ADD mpd.replay.failed, mpd.replay.started, play.teamBackpack.discardAsk; CHG play.teamBackpack.applied (en), play.teamBackpack.failed (en), play.teamBackpack.failedOutcome (en), play.teamBackpack.refused, play.teamBackpack.unknown, playx.audioClip.retryHint, "playx.backpack.clueImages %lld", playx.backpack.gameUnavailable, playx.backpack.unavailable, playx.os.anchors, playx.os.empty, playx.os.private. No English value contains Chinese. Chinese values are correct and short (e.g. 丢弃这件道具？, 新一局已开启, 没能开启新一局，请重试, 现在无法操作，请稍后再试). All keys the new code uses exist in both languages (checked: playx.backpack.noTasks, playx.themeRecords.reload, playx.phase.needsReadback, cy.error.offlineDetail, playkit.sensor.micDenied, playkit.media.openSettings, playx.themeRecords.teamCardMissing and others).
- Compile reading: no break found. PlayServerReason, PlayItemRow, PlayReadPhaseRow and PlayOfflineLine are new and declared once. The CYEmptyState, CYInlineError(text:retryTitle:retryIdentifier:) and CYEmptyStateView(systemImage:title:) argument orders match their inits. The only caller of PlayTeamBackpackSections(active:) (PlayThemeBackpackView) was updated. `PlayTeamCommandDisplayKind` switch is exhaustive. AVFoundation is imported for AVAudioApplication (iOS 17 target). The memberwise inits used in the tests are reachable through testable import of Questify (Core is in the app target).
- Tests that must be green: PlayThemeRecordsPaginationTests (new: testReplaySaysWhatHappened, testTaskButtonOnlyWhereThePageCanFinishTheAction, testTeamBagIsReadAgainOnlyAfterAnAnswer, testServerReasonIsShownInChineseOnlyAndNeverAsACode, testCheckReasonIsOnePlainLine, testGameplayActionWithoutAClientSaysSo, testHelpSheetClosesWhileItsListIsRead, testQuietPhasesSayNothing); test_games_play_items_1226.py (9 pass at head); test_rm02_team_shared.py, test_games_play_truth_1224.py, test_games_station_1224.py, test_live_stop_page_hosts.py, test_official_preference_ui_regressions.py, test_play_operating_summary_lifecycle.py, test_runtime_dependency_wiring.py (pass at head). I ran the contract checks that name the changed files or keys plus the localization/copy checks, at base and at head: the same 7 fail on both (red on base already, among them test_personal_theme_backpack_contract.py::test_native_review_is_required_before_confirm and test_cb50_error_catalog), and the PR adds no new red. No host-states entry is involved (App files only).
- Lead should look at: App/PlayThemeRecordsView.swift:55, Core/PlayThemeRecords.swift:207, App/PlayTeamBackpackView.swift:19, App/PlayTeamBackpackView.swift:57, App/PlayTeamBackpackView.swift:520, App/PlayThemeBackpackView.swift:393, App/PlayThemeRecordsView.swift:87 (the "in progress" text now shows only when outcome != .inProgress, to avoid saying it twice; intent reads right)
- Shared with other PRs: Resources/Localizable.xcstrings — 1327, 1329, 1335, 1339, 1345; same key no (I diffed the keys of all six PRs: none overlap with 1326's), and `git merge-tree` of 1326 against each merges clean.

## PR 1327
- Head: f1eb965f7312f67fb20c420ae60c4cb758beae36  (branch ui/games-play-tools-1226)
- Base: origin/ui/batch-1222-b32 at 915faa21f
- Size: 21 files, +496 −185
- Files: App/MPGap/PlayRoam/{PlayCompanionBoardView, PlayEmptyStateCard, PlayLeadBar, PlayRunNoticeBanner, PlayToolsAndLeadSheetView}.swift, App/{PlayAdvancedTeamViews, PlayAdvancedTurnBlock, PlayAdvancedView, PlayInPlayTools, PlayPlayerActionReviewHost, PlayPlayerAndCircleViews, PlayPlayerLeaderboardView, PlayPlayerTeamStatusView, PlaySharedPlanLifecycleView, PlayerTaskEvidenceReview}.swift, Resources/Localizable.xcstrings, Resources/NativeNavigationLocalizations.fragment.json, Resources/PlayAdvancedTeamLocalizations.fragment.json, Resources/PlayerTaskEvidenceReview.xcstrings, Tests/AppUnitTests/PlayPlayerTeamStatusTests.swift, Tests/ContractChecks/test_games_play_tools_1226.py
- Commits:
  - 008a1c70e Player tools and team sheets: honest states, no codes, reachable at the largest text
  - f1eb965f7 Run notice: our own line in English
- Proposal: FAULT
- Faults / questions:
  1. [CERTAIN] App/PlayInPlayTools.swift:810 — the new clue-drawer close is `Button("action.done")` at `.confirmationAction`, which is the right side. The left (`.topBarLeading`) holds the backpack button. The rule is that a sheet's close button sits on the left. — Smallest repair: put the close at `.cancellationAction`/leading and move the backpack button to the trailing side.
  2. [LIKELY] App/PlayInPlayTools.swift:727 and :749-750 — `readState` returns `.failed` even when a bag is already shown (the test pins `.failed(message: nil), bag: true` → `.failed(nil)`). A failed re-read above the clues still on screen then says 加载失败 (mp.common.loadFailed). The rule asks for 刷新失败，请重试 on a failed pull. — Smallest repair: when `hasBackpack` is true, use the refresh-failed key.
  3. [LIKELY] App/PlayAdvancedView.swift:519 — on the Chinese page `PlayBusinessRefusalView.line` returns `refusal.tip` raw. For QUALIFICATION_LOST/PASS_REQUIRED that is the server `message` (Core/PlayBusinessRefusal.swift:31), unfiltered, so a code or a long text can show. Every other path in this PR goes through PlayerSafeMessage.display. — Smallest repair: `PlayerSafeMessage.display(refusal.tip) ?? <own Chinese line per next>`.
- Localizable.xcstrings keys this PR changes (no ADD): advancedTeam.auto, advancedTeam.expired, advancedTeam.leader, advancedTeam.leaderOnly, advancedTeam.progress, advancedTeam.turnsRecorded, advancedTeam.unavailable, playerEvidence.photo.uploaded (en), playerEvidence.scan.manualDetail, playerEvidence.serverAuthority, playx.advanced.authority, playx.advanced.continue, playx.leadBar.leader, sharedPlan.writesOff. The same values are mirrored in PlayAdvancedTeamLocalizations.fragment.json and NativeNavigationLocalizations.fragment.json; PlayerTaskEvidenceReview.xcstrings changes photo, submit, submitDetail, title, upload and uploadDetail. No English value contains Chinese. Chinese values are correct (e.g. 角色自动分配, 由你分配角色, 已完成轮次, 轮次已完成, 队伍状态暂不可用, 提交后核验任务码, 凭证提交后核验, 本站进度, 仅供查看, 确认凭证, 上传后还需提交任务). The new English lines in Swift ("This run isn't open right now", "This run has ended", "Your self-play pass is no longer valid", "Your registration is no longer valid") contain no Chinese. All keys the new code uses exist in both languages (playTools.boardRank %lld, growth.unknownValue, playx.advanced, sharedPlan.outcome.applied/failed, playx.phase.unknown/completed, play.ritual.done, action.done, g1tj.circle.reload in ParityG1TeamJourney, nativeCondition.role.* in NativeConditionAuthor).
- Compile reading: no break found. The `cyHaptic(_:trigger:where:)` signature and `CYHapticTransition.isOn`/`turnedOn` exist; `.impactMedium` exists. CYSectionFailure(detail:message:actions:) matches its init. The `PlayBusinessRefusal.Next` switch is exhaustive (needPass, signup, missing). Matching `.failed(let message)` against `failed(message:)` is valid. `onTeamBroadcast` returns a non-optional String, so `Announcement(note)` compiles. `locale` exists in PlaySharedPlanLifecycleView and PlayPlayerActionReviewHost.
- Tests that must be green: PlayToolsHonestStateTests (new, in PlayPlayerTeamStatusTests.swift), PlayPlayerTeamStatusTests; test_games_play_tools_1226.py (9 pass at head); test_qa382_qa096_play_hint_and_request_number.py, test_advanced_team_ui_contract.py, test_play_player_action_review.py, test_player_evidence_review_journey.py, test_play_player_team_status.py, test_runtime_dependency_wiring.py (pass at head). I ran the contract checks that name the changed files or keys plus the localization/copy checks, at base and at head: the same 13 fail on both and the PR adds no new red. Among those already red on base: test_play_player_leaderboard.py (3, missing playerLeaderboard.* keys and 'Text(verbatim: name)') and test_play_player_submission_status.py (2). No host-states entry is involved.
- Lead should look at: App/PlayInPlayTools.swift:805-813, App/PlayInPlayTools.swift:722-731, App/PlayAdvancedView.swift:518-526, App/PlaySharedPlanLifecycleView.swift:23 (`model.message == nil` → skeleton; if `load()` is guarded out by `!isCurrent` the skeleton stays, as the old loading text did), App/MPGap/PlayRoam/PlayEmptyStateCard.swift:68
- Shared with other PRs: Resources/Localizable.xcstrings — 1326, 1329, 1335, 1339, 1345; same key no (none of 1327's 14 keys is changed by another of these PRs), and `git merge-tree` of 1327 against each merges clean. The other resource files are not shared.

## PR 1329
- Head: 09868e90e0890f16a468c22957d46e0954d80929  (branch pr/1329, read once as fetched)
- Base: origin/ui/batch-1222-b32 at 915faa21f
- Size: 15 files, +818 −318
- Files: App/NativeR2/Games/NativeGameSensorKit.swift, App/NativeR2/Games/NativeGameTimedKit.swift, App/PlayDeviceTaskViews.swift, App/PlayExperienceView.swift, App/PlayHUD.swift, App/PlayHUDCharacterLine.swift, Resources/Localizable.xcstrings, Resources/PlayTaskOutcome.xcstrings, Tests/AppUnitTests/NativeGameSensorKitTests.swift, Tests/AppUnitTests/PlayReadCompositionTests.swift, Tests/ContractChecks/test_games_kits_a_1224.py, test_games_kits_b_1224.py, test_games_play_truth_1224.py, test_live_stop_page_hosts.py, test_play_task_outcome_journey.py
- Commits:
  - c52dc1e6b Play games: only the clock redraws while a timed or sensor game runs
  - 09868e90e Running play: check question survives a new route version; failed finish, skip or send says so; largest text
- Proposal: FAULT (raised from the reader's QUESTION: a CERTAIN item breaks a listed rule)
- Faults / questions:
  1. [CERTAIN] App/NativeR2/Games/NativeGameSensorKit.swift:635 — compass drift line and its 跳过此站 button lost the `!noData` condition (base line 438: `if stage.phase == .running, stage.compass.driftHint, !noData`). With missing samples / no sensor, the drift line now shows beside "playkit.compass.noData" from NativeCompassStatus. A pure redraw refactor changed behaviour. — Smallest repair: pass `noData` into NativeCompassDrift and gate the drift block with `!noData` again.
  2. [CERTAIN] App/NativeR2/Games/NativeGameTimedKit.swift:292 — the accessibility label of the running stopwatch was "playkit.stopwatch.hidden" once the figure hides (elapsed >= 1000). Now it is always "playkit.challenge.clock", and the value reads "—— · ——". VoiceOver no longer says the clock is hidden. — Smallest repair: set the label inside NativeTimedClockValue too (it reads clock.elapsed): hidden when stopwatch, running and elapsed >= 1000.
  3. [LIKELY] App/PlayExperienceView.swift:1355-1362 — the new guard toasts "playx.run.end.failed" (没有结束，刷新后再试) every time `model.clock.phase != .ended` after `endRun` returns. `endRun` (Core/PlayExperienceCoordinator.swift:1205) also returns at once when `runStorageBusy` is set. canManageRun does not check that flag, so it stays true until the local write lands. A second hold of 结束 (CYHoldToEnd onEndNow, line 1253) during the first save says "didn't end" while the first call ends the run and opens the finish screen. On a signed-out/unauthorized end, invalidate() clears the clock, so the toast also shows over the sign-in. The comment "Offline" is wrong too: the run ends locally whatever the network does. — Smallest repair: toast only when endRun really failed (e.g. return a Bool / check issue == .persistenceUnavailable), not on an early-return guard or unauthorized.
  4. [LIKELY] Resources/PlayTaskOutcome.xcstrings state.failed/detail.failed — the failed stop-task read now says 本站任务加载失败 / 检查网络后重试. The rule for a failed pull is 刷新失败，请重试. Lead decides whether this read counts as a pull. — Smallest repair: if it is a pull, use 刷新失败，请重试 (and the English counterpart), and update test_play_task_outcome_journey.py.
  5. [CERTAIN, scope] App/PlayHUD.swift:892 (removed lines) — the "playHUD.os.privateBuild" line is taken off the operating-system sheet. No commit message mentions it, and the key stays unused in Localizable.xcstrings. — Smallest repair: name it in the commit, or leave it for its own PR.
- Notes verified (no fault): PlayUnsentLine switch is exhaustive (default). The enum patterns `.rejected?` and `.unknownResult?` compile. cancelReview/submitUnsent/recover/retryExact/refreshAuthoritative/pending/canInteract exist on the coordinators used. PlayKitReactionRun is Equatable, so `next != reaction` compiles. PlayKitSensorStageModel is Observable, so the child views track it. The two `.cyToast(verbatimMessage: $runEndLine)` sit on exclusive branches (line 183). 不拍照，继续 keeps the refusal reason (PlayExperienceIssueView) and shows done only from server state. PlayCheckAsk runs the probe in an unstructured Task, so a page-task cancel does not cancel it. No colour, CheinDesign or game HTML change. No server text or address.
- Tests that must be green: NativeGameSensorKitTests.testACompassSampleDoesNotRedrawTheWholeScreen, NativeGameSensorKitTests.testTheRunningClockTellsItsReadersOnlyAboutANewReading, PlayReadCompositionTests.testCheckQuestionSurvivesANewRouteVersion / testContinueWithoutPhotoIsDoneOnlyWhenRecorded / testUnsentSubmissionHasALineAndASentOneHasNone; ContractChecks test_games_kits_a_1224.py, test_games_kits_b_1224.py (SensorSamplesRedrawOnlyTheirOwnView), test_games_play_truth_1224.py, test_live_stop_page_hosts.py, test_play_task_outcome_journey.py, test_play_timed_display_localization.py (pins PlayKitTimedChallengeView, not changed here). No test covers faults 1–3. The timing-based PlayCheckAsk test (150 ms / 30 ms sleeps) may be flaky on CI.
- Lead should look at: App/NativeR2/Games/NativeGameSensorKit.swift:627-650, App/NativeR2/Games/NativeGameTimedKit.swift:291-292 and 932-936, App/PlayExperienceView.swift:1355-1365, 2218-2229, 2362-2367, 2920-2938, 2957-3018, Core/PlayExperienceCoordinator.swift:1205 (endRun guard), App/PlayHUD.swift:892
- Shared with other PRs: Resources/Localizable.xcstrings — 1329 adds only key `playx.run.end.failed`. Compared by parsed keys against 1326, 1327, 1335, 1339, 1345: none adds, changes or removes that key. None changes a key 1329's code uses (playkit.error.network, orientScore.notice.notSent, playkit.pendingBoundary, playkit.reconcile, playkit.retryExact, playkit.photo.verdict.*, playx.refresh). Same entry: no. A textual merge conflict is possible only if a neighbouring insertion lands near "playx.run.end.hold": none of those PRs touches playx.run.*. Resources/PlayTaskOutcome.xcstrings: no other listed PR changes it. No other open PR in 1320–1360 touches 1329's App or test files.

## PR 1330
- Head: 06803459bb4860315a6f65a94dd27699839af92b  (branch pr/1330, read once as fetched)
- Base: origin/ui/batch-1222-b32 at 915faa21f
- Size: 10 files, +424 −50
- Files: App/CheinDataL03RoamWalkLive.swift, CheinUI/Sources/L01Frame/L01Roam.swift, CheinUI/Sources/L03RoamLive/{L03LiveSample, L03Map, L03RoamWalkData, RoamMapView, RoamStartView, RoamWalkLiveView}.swift, CheinUI/Tests/L03RoamLiveTests/WalkFaultTests.swift, Tests/ContractChecks/test_roam_walk_live_1226.py
- Commits:
  - 9c14c1856 next account gets its own recorder
  - 2043fb76d walked line no longer goes away with every GPS sample
  - b274805d3 after an end that did not settle, no 继续漫游
  - 48634fd50 location refused/off says why, opens Settings; no old reason over a running walk
  - f265d1d86 largest text: start/end buttons reachable
  - 85d012441 closure for the Settings button
  - e84598e4d permission given in Settings / without first fix is taken up
  - 5520864b2 roam-start: failed route read says so with 重试
  - 8f72c815c roam-map: failed reads not shown as empty
  - 48a26d57e roam: 重试 shows the read, passport loading state
  - 2597439a2 roam-start: reads again after 登录; tests
  - 9b1fa746c restored walk without location agreement can be agreed to and continued
  - 06803459b 让附近的人看到我 not offered in 1.0, nothing sent for it
- Proposal: FAULT (raised from the reader's QUESTION: a CERTAIN item breaks a listed rule)
- Release gate / walk visibility (checked, no fault): no route gate, lease or capability file is in the diff (ReviewedPlayerWriteLeases, ChinaReviewedRouteCapability, AgeSessionGate untouched). ReviewedPlayerWriteLeases.swift:57 still refuses `api/roam/presence`. In the L03 adapter, `nearbyPresenceOffered = false` (line 47) forces presenceAccepted false in start and resume. setPresence(visible: true) returns nil (only off can go out, via the existing visibility-off path). The snapshot hides presenceAvailable/On/Error, so no switch, banner or toggle is drawn. agreeAndResume sends only the location consent, and calls owner.resume without presence. No position is sent to others and no walk is shown to others. Debug/Release split: the flag is a plain constant, the same in both builds. No `#if DEBUG` name is used in Release code. The sample (L03LiveSample) only drops its presence fields. Note for lead (not this PR's change): the old walk screen App/RoamLiveSessionView.swift:1188 still draws its own "roam.live.presenceConsent" toggle and passes presenceAccepted straight to the shared recorder. It is reachable through QuestifyApp.playerLiveRoam and MPReviewedPageScreen roam liveDestination. Only the unchanged transport gate (line 57) stops its sends, so the commit line "nothing is sent for it" holds for the new page by its flag and for the old one only by that gate.
- Faults / questions:
  1. [CERTAIN] App/CheinDataL03RoamWalkLive.swift:347-357 with 259 — in agreeAndResume, the consent-save failure path calls `owner.resume(purposeAccepted: false)` directly and does not reset `pausedWithoutFault`. When the walk was paused by 暂停 or by leaving the page (pausedWithoutFault = true) and the consent save then fails, the recorder sets consentRequired. currentIssue returns `.none` for a paused walk with pausedWithoutFault, so no 位置授权未保存 banner shows and 同意并开始 comes back as if nothing happened. That is a refusal shown as nothing. — Smallest repair: set `pausedWithoutFault = false` at the top of agreeAndResume (as resume/recover/start do).
  2. [LIKELY] CheinUI/Sources/L03RoamLive/RoamWalkLiveView.swift:135 — L03WalkNoticeRule hides `.offline` whenever phase == .active. Before, the "网络未连接，轨迹先存在本机，联网后同步" banner also showed over a running walk. If the recorder reports offline while staying active (unread: whether flushReveal failure keeps phase .active), the player no longer learns the line is only on the phone. — Smallest repair: keep `.offline` shown in .active, and hide only foregroundRequired/consentRequired.
  3. [LIKELY] CheinUI/Sources/L03RoamLive/RoamMapView.swift:837 (pastFail 漫游记录加载失败) and RoamStartView.swift banner (L03Text.routeFail 线路加载失败) — new failed-read lines instead of 刷新失败，请重试. Lead decides whether a list read counts as a pull. The retry in liveFailedRow calls loadLive() without a busy guard, so a second tap starts a second read. — Smallest repair: use the house line if it is a pull; disable 重试 while a read runs.
  4. [LIKELY] ask in private — App/CheinDataL03RoamWalkLive.swift:150
- Tests that must be green: CheinUI/Tests/L03RoamLiveTests/WalkFaultTests.swift (new), OpenRowsTests (L03WalkSnapshot init gained endRequested with a default), Tests/ContractChecks/test_roam_walk_live_1226.py (WalkRecorder, StartAndMap, RoamTab), Tests/CoreTests/RoamLiveSessionTests (unchanged recorder; uses .locationQuality). Base contract checks: none pins the removed strings (checked: controller cache, currentRouteTrack, snap.issue banners, mode = "offline", requestLocation, presence lines, passport-loading). L03 host-states.txt: no new state needed (banners, not states). No test covers fault 1.
- Lead should look at: App/CheinDataL03RoamWalkLive.swift:47, 58-75 (recorder swap runs prepare() from snapshot()), 150, 255-261, 347-360, 413-416; CheinUI/Sources/L03RoamLive/RoamWalkLiveView.swift:130-141, 518-527, 581-606; App/RoamLiveSessionView.swift:1188; App/ReviewedPlayerWriteLeases.swift:57
- Shared with other PRs: none (no file shared with any pr/1320–1360 ref).

## PR 1331
- Head: e259ef166c68eefd37a858de47fb10bde025af77  (branch pr/1331)
- Base: origin/ui/batch-1222-b32 at 915faa21f
- Size: 11 files, +224 −8
- Files: App/AppSession.swift, App/NativeSessionLinkIntake.swift, App/SessionRestorationRetrySection.swift, CheinUI/Sources/L01Frame/L01Login.swift, CheinUI/Sources/L01Frame/Session.swift, CheinUI/Sources/L15Account/L15AppUpdateGate.swift, CheinUI/Tests/L01FrameTests/SignInBackTests.swift, CheinUI/Tests/L01FrameTests/SignOutPathTests.swift, Tests/AppUnitTests/ExpiredSessionCooperationTests.swift, Tests/AppUnitTests/MPParityDeepLinkRouteTests.swift, Tests/ContractChecks/test_session_and_links_allin_1226.py
- Commits:
  - 7ff270a97 Another person never gets the pages an expired sign-in left open
  - 23b59d837 Sign-in: the code step never stays without its number
  - d49ed4588 A new person after an expired sign-in finds none of the first person's copies
  - c2b6b58f5 A link opened while a sheet is up shows its page
  - 17d68a036 Update cover: the keyboard goes away first
  - e259ef166 Expired-session test: import the module of the head-count store
- Proposal: OK
- Faults / questions: none found by reading.
  Checked: `lastMemberID` (UserDefaults, id only, per storage scope) is set in commitAuthenticatedSession, cleared in forgetMember, and left alone by expireIfMatching and by the 401-at-launch branch of bootstrap. So commitNewSession compares `account?.id ?? lastMemberID` and runs forgetMember for another person after an expiry, also after a restart. All Release sign-in paths (phone, WeChat, phone-link) go through commitNewSession. Only the Debug-only `login(username:password:)` (passwordLoginCompiledIn) calls commitAuthenticatedSession directly, without that comparison, which is not a Release gap. L01Session.heldAccountID is set only on an expiry with held pages. The new `(.signedOut, .signedIn)` case closes the held pages only for a different id, and the same id keeps the stack and the sheet (the test pins this). A real sign-out clears heldAccountID. The switch keeps `default`. NativeSessionLinkSheets uses PlayerJourneySignInPresenter.closeSheets/isCover, which are internal and main-actor and have the closure shape it passes. The `CheinOpenRequest.id` (UUID) onChange compiles. `codeStepLostNumber` is nonisolated static and pure. The host's model.clear() on disappear resets the coordinator, so `onChange(of: channel?.sent, initial: true)` does not set the code step again without a number. The new contract check's split markers (`func commitNewSession(`, `private func commitAuthenticatedSession(`, `func expireIfMatching(`, `func sync(shows:`, `else if let window`, `func body(content: Content)`, `private func takeDeepLink()`) all exist at the head. Existing intake checks (test_links_native_pages takeEntry block, test_journey_invite/seats/settle branches, test_player_release_gate classification) still match.
- Tests that must be green: SignInBackTests.theCodeStepNeedsItsNumber, SignOutPathTests.anotherPersonNeverGetsTheHeldPages, SignOutPathTests.aSignOutHoldsNoPagesForTheNextPerson (plus existing SignOutPathTests), ExpiredSessionCooperationTests.testAnotherPersonAfterAnExpiryFindsNoCopiesOfTheFirst and testOpenFormPageSurvivesExpiryAndTheSameAccountsSignIn, LinkPageTableTests.testAnOutsidePageClosesOnlySheetsThatMayClose (MPParityDeepLinkRouteTests.swift), test_session_and_links_allin_1226.py, test_links_native_pages.py, test_journey_invite_live_handover.py, test_journey_seats_live.py, test_journey_settle_live.py, test_city_game_links.py, test_player_release_gate.py
- Lead should look at: App/NativeSessionLinkIntake.swift:46 (the UIKit dismiss of the root's sheets starts in the same update that L01OpenIntake's `.task` opens the page. Not a fault by reading, but no test runs the two together on a device), App/NativeSessionLinkIntake.swift:146 (the landing waits for the dismiss; with a locked sheet up it is set at once under that sheet, as before), App/AppSession.swift:3459, CheinUI/Sources/L01Frame/Session.swift:483
- Shared with other PRs: none

## PR 1332
- Head: 612400a289d9c9d9b151ec83bbc349867546b0ff  (branch pr/1332)
- Base: origin/ui/batch-1222-b32 at 915faa21f
- Size: 17 files, +791 −139
- Files: App/CheinDataL01FrameLive.swift, CheinUI/Sources/L01Frame/{L01Clubs, L01ClubsKit, L01FrameData, L01HomeA1, L01Me, L01MeLive, L01PostFeed, L01Template, Shell}.swift, CheinUI/Tests/L01FrameTests/{ClubEventsLineTests (new), Contract, FeedPagesTests (new), HomeFeedReadTests (new), MeNumbersTests (new)}.swift, Tests/AppUnitTests/QA206RoamNearbyTests.swift, Tests/ContractChecks/test_allin_02_home_1226.py (new)
- Commits:
  - 35fb9257a Home: the 发现 feed reads the tab on screen and never calls an unread list empty
  - 166cb39c4 Home: coming back keeps the feed; another account never shows the first one's counts
  - 0dfcd3fea Home: 附近 tells an activity from a topic with the same number
  - 9b978beaf Home: 创建俱乐部 is hidden where club hosting is closed
  - e71f70231 Me: 未上榜 and 还没有填写简介 only when the server said so
  - 198e62ca3 Me: another account starts from nothing, and a failed re-read keeps the shown profile
  - 6f63dd667 Me: older own posts load as the player scrolls, and a page that failed offers 重试
  - 885871cd5 Post feed: reads on to its end and keeps the place, for one person at a time
  - 33d419350 Post feed and 我的: a post just published or edited is read when the composer closes
  - a4814d4d8 Clubs: another person's clubs leave at once, and an unread directory is not an empty one
  - ca882260b Clubs: 暂无活动 only for clubs whose events the server answered for
  - 142dd6a5d Clubs: an unread directory leaves the player's own clubs on their tab
  - ecaec46e4 Templates: 玩法 that could not be read offers 重试, not an empty category
  - 094c2c02c Frame: VoiceOver hears the outcome line, and 正在加载 in the app's language
  - 612400a28 Home: the bell counts only messages that 通知 lists
- Proposal: FAULT (raised from the reader's QUESTION: a CERTAIN item breaks a listed rule)
- Faults / questions:
  1. [CERTAIN] CheinUI/Sources/L01Frame/L01MeLive.swift:172 (with :105 and :160) — 33d419350 bumps `postsRevision` on every close of the composer, also a cancel with nothing posted. With 主页 › 帖文 on screen, `L01MePostsRead.needsRead` sees the changed revision and `loadPosts()` reads again. That read sets `ownPosts = result` with no condition, so a failed or offline read replaces the list on screen with the 帖文加载失败 box. The profile (`load`, :128) and the pull (`refresh`) keep what is shown on the same failure, and so does PostFeed (`keepsShown`). Only this path drops the shown page. Smallest repair: in `loadPosts`, after the cancel guard, `if case .loaded? = ownPosts, case .failed = result { return }` (or `L01PullKeep.keepsShown(ownPosts, after: result)`).
- Tests that must be green: HomeFeedReadTests (all 7), FeedPagesTests (all 5), ClubEventsLineTests, MeNumbersTests, Contract.swift themeCardsOpenTheTopicTemplateAndGameCardsOpenThePlayTemplate, QA206RoamNearbyTests.testTheBellCountsOnlyConversationsWithARow, test_allin_02_home_1226.py, test_native_d_b_1224.py (it asserts there is no `Text("Loading")`, which this PR removes). No base contract check or test pins a removed or changed string; I grepped keepOnFailure, club.groups, l01Posts, loadFeed(, feedFailed, intro.isEmpty, pointsRank.map, `outcome != nil,` and the old Shell task. No new host states.
- Lead should look at: CheinUI/Sources/L01Frame/L01MeLive.swift:172, CheinUI/Sources/L01Frame/L01HomeA1.swift:832 (`continue` reads page after page while each page holds only known cards and `hasMore` stays true. No upper bound if the server ignores the page number), CheinUI/Sources/L01Frame/L01HomeA1.swift:684 (appear keeps the feeds of the same owner and city), CheinUI/Sources/L01Frame/L01PostFeed.swift:228 and :299, App/CheinDataL01FrameLive.swift:164 (the old own-posts controller is no longer retired before the new first page comes back), CheinUI/Sources/L01Frame/L01FrameData.swift:291 (new protocol requirement `l01PostsPage`. A default exists in the extension, so ScriptedHome, L01LiveSample and the other conformers compile)
- Shared with other PRs: none

## PR 1333
- Head: 5575d3c88a7dbf3ef4c227795ce81caebc0f2091  (branch pr/1333)
- Base: origin/ui/batch-1222-b32 at 915faa21f
- Size: 17 files, +557 −60
- Files: App/CheinDataL03PlaceDetailPartsLive.swift, App/CheinDataL03RoamLiveLive.swift, L03RoamLive/{L03Model, L03PlaceDetailParts, L03R4Kit, L03RoamLiveData, OfficialViews, POIDetailLiveParts, POIDetailLiveView, PlaceCardModel, PlaceCardSheet, RoamNearbyView}.swift, L20Play/{L20PoiLive, Poi}.swift, CheinUI/Tests/L03RoamLiveTests/PlacesLiveTests.swift, CheinUI/Tests/L20PlayTests/PoiLiveRuleTests.swift, Tests/ContractChecks/test_places_live_1226.py
- Commits:
  - c98e815a2 poi-challenge: retry no longer stays on the skeleton
  - a40686e05 poi-challenge: only a wrong answer marks the option wrong
  - 25cb7c734 poi-challenge: the finished place stays after the badge wall
  - 007461a8c poi-challenge: a refused camera says so and opens Settings
  - 28d4eb9be poi-detail: retry of a check-in is sent again
  - 8e5e94039 poi-detail: a photo the server refused can be taken again
  - 33d046ff9 poi-detail: coming back keeps the place, a finished place offers the review
  - 015f531d4 poi-detail: check-in and reviews follow the signed-in account
  - d786cd625 poi-detail, official-route: rows and figures not cut at largest text
  - 360b688a6 roam-nearby: cut-off read, 登录 and Settings no longer leave a dead state
  - dc6826790 roam-nearby: failed or missing read not shown as an empty area
  - b353ece37 roam-nearby: team faces and counts are the server's
  - 44054b214 roam-nearby: the note to the captain is sent
  - 61172a14a roam-nearby: an application without an answer is not called failed
  - ceadb4846 roam-nearby: a sheet closes when its team is gone
  - 2f2653710 official-routes: a route with a topic's number opens the route
  - 6bbfb153a official-routes: a cut-off pull keeps the list
  - cc9c375d3 place-card: a saved place shows as saved
  - 5575d3c88 poi-challenge: a refused location is not called too far away
- Proposal: OK
- Faults / questions:
  (none found by reading)
  Location / walk check (CERTAIN): no route gate, registry or release-route list is touched (check_release_routes.py: ok, same 498 literals as base). nearbyGate() is unchanged; the nearby read still sends only the player's own query point to GET /api/team/nearby as before (UsageConsentLocationGate kept in the adapter). New: the read also runs when location is allowed but without a fix (fallback point, RoamNearbyView.swift:169) and again on return from Settings (scenePhase, :312); both are the player's own query, nothing shown to others. poi-challenge still sends the player's own coordinate to the complete call only, as before. No walk or position is shared.
  New protocol requirement L03RoamLiveData.applyToTeam(id:note:) has a default in the extension (falls back to applyToTeam(id:)); live adapter implements it; NearbyTeamCoordinator.prepare(_:note:now:), uncertain, reportedJoinedCount/reportedMaxMembers and "nearby.unknown" exist at head. New enum case L03CheckInFailure.photoRejected: the only switch (POIDetailLiveParts failureRow) handles it.
- Tests that must be green: PlacesLiveTests (retryReusesTheOpenAttempt, nearbyReadsAgainWhenItComesBack, nearbyCountsOnlyAnAnswer, teamCountsComeFromTheServer, onlyTeamSheetsNeedTheirTeam, routeAndTopicMayShareANumber, placeCardKnowsWhetherTheFlagCame), PoiLiveRuleTests (onlyTheServersVerdictMarksTheOptionWrong, aFinishedPlaceIsNotReadAgain), Tests/ContractChecks/test_places_live_1226.py (19 passed on an export of the head). The 59 contract files that name the changed files: same result as base (20 failed + 1 error at base too, none new).
- Lead should look at: CheinUI/Sources/L03RoamLive/RoamNearbyView.swift:169 and :312 (reads with fallback point / on return from Settings), RoamNearbyView.swift:369 (the 给队长的话 field already existed at base but was not sent; now it is sent — a fix, not a new field), PlaceCardSheet.swift:237 (a tap on 收藏 with unknown flag reads first; when already saved it only shows saved), POIDetailLiveView.swift:155 (a failed read on return keeps the place silently; not a pull), L20Play/L20PoiLive.swift:116 and :280 (new camera-refused line; English is two sentences)
- Shared with other PRs: none

## PR 1334
- Head: b4c2560a3eddccdeba70ed29d0b7ebc23f2d5b41  (branch pr/1334)
- Base: origin/ui/batch-1222-b32 at 915faa21f
- Size: 11 files, +474 −90
- Files: App/CheinDataL04PassportLive.swift, L04Passport/{HistoryPage, L04Chrome, L04PassportData, L04RecordLive, L04SealKit, PassportPage, RecordShareSheet}.swift, CheinUI/Tests/L04PassportTests/{LiveFaultsTests, RecordShareTests}.swift, Tests/ContractChecks/test_passport_live_1226.py
- Commits:
  - a14d8b260 roam-history: interrupted first read ends on the error with its retry
  - 1d3f9a97a roam-history: no walks yet, 正在漫游, 同步中 read again on return; sign-out clears last account
  - b131c03f2 roam-history: 加载更多 reads walks past the first 300; no partial total
  - 2969a6c0e roam-record: 点亮的地点 repeats the settled counts, not claimed empty when unknown
  - 0406c208e roam-record: 到达 and 印章 show — when the walk kept no list
  - d632f801c roam-record: finish time not shown as 出发, no time is not 1970
  - 7af3ce518 Share this roam: hidden ends cannot change while the link is made
  - 7737a4733 roam-passport: no unlit week / empty streak card when growth read failed
  - 34f041094 roam-passport: coming back offline keeps the passport shown
  - 64f4824d1 Largest text: passport rows, roam cards, history figures wrap
  - de6dc92ba VoiceOver says the short line of the passport pages
  - d0eedede9 roam-record: settled counts written as bilingual pairs
  - bb0450580 Share this roam: no link choice while this build cannot make a link
  - 22a14255e Test: name the type of the share reasons
  - b4c2560a3 Comment: name the snapshot route by its constant
- Proposal: FAULT
- Faults / questions:
  1. [CERTAIN] CheinUI/Sources/L04Passport/RecordShareSheet.swift:42 with :278 — guest (signed out) opens 分享这次漫游 from a local walk (App/RoamHistoryViews.swift:607): makeRoamShareSnapshotPublisher() is nil, so offered(linkOpen: false, reason: .signedOut) returns .linkClosed; the `if imageOnly != .signedOut { stopButton }` guard no longer hides 停止分享我的全部足迹, and its tap goes to recordShareStopAll (App/CheinDataL04PassportLive.swift:772) → socialRoamCapabilities() is nil without an account → false → error line 停止分享失败… every time (a button that can only fail; before the PR it was hidden for guests). — Smallest repair: in offered keep .signedOut (`reason == .signedOut ? .signedOut : (linkOpen ? reason : .linkClosed)`) and change the loop in RecordShareTests.recordShareOffersALinkOnlyWithAPublisher accordingly.
  2. [LIKELY] CheinUI/Sources/L04Passport/HistoryPage.swift:228-245 — live, more than 300 walks (nextBefore set) and the summary read failed (summary nil): km, trips and time are all nil, so CheinPaperStats is drawn with no items (an empty totals block). Not verified how CheinPaperStats draws an empty list. — Smallest repair: draw totals only when items is non-empty.
  Location / walk check (CERTAIN): no gate opened. The share link path is closed further: imageOnly now returns .linkClosed when no snapshot publisher exists, recordShareLink refuses on any imageOnly, and the contract check pins that roam/share/snapshot is not in AppCompositionRoot.writeApprovalPaths. With linkClosed the sheet map shows the whole route and all places (RecordShareSheet map) only for 存成图片, the player's own picture path as before. check_release_routes.py: ok, same as base.
  New protocol requirement L04PassportData.l04MoreHistory(before:) has a default extension (.empty) and the live adapter implements it. L04RecordWire.setOut now returns CheinCopy?; its only caller is updated. New case RecordShareImageOnly.linkClosed: the only switch (RecordShareText.reason) handles it.
- Tests that must be green: LiveFaultsTests (historyReadsAgainOnlyWhereAWalkMayHaveEnded, olderWalksJoinTheListAcrossThePageBoundary, recordSaysNothingAboutPlacesItDoesNotKnow, recordRepeatsTheSettledCounts, recordSetOutLineIsTheStartOrOnlyTheDay, passportShowsNoWeekItDoesNotKnow), RecordShareTests.recordShareOffersALinkOnlyWithAPublisher, Tests/ContractChecks/test_passport_live_1226.py (10 passed on an export of the head), test_walk_share_revoke_first.py (still finds model.kept(step)). The 10 contract files that name the changed files: same as base (1 failure at base too, test_w2_04_p2_member_tools).
- Lead should look at: CheinUI/Sources/L04Passport/RecordShareSheet.swift:42, :278; App/CheinDataL04PassportLive.swift:730, :772; CheinUI/Sources/L04Passport/HistoryPage.swift:228-245, :418 (load more: a failure says 漫游记录加载失败 and keeps the button)
- Shared with other PRs: none

## PR 1335
- Head: c35b7f9ceffbee6ae9021292bcc49fbd1de98156  (branch pr/1335)
- Base: origin/ui/batch-1222-b32 at 915faa21f
- Size: 20 files, +632 −372
- Files: App/MPGap/PlayShell/PlayPlaceFacts.swift, App/MPGap/PlayShell/PlayScoreScreenView.swift, App/NativeR2/Games/NativeGameHintSheet.swift, App/PlayBranchHistoryView.swift, App/PlayFinishLoopSections.swift, App/PlayFinishRouteCardView.swift, App/PlayHelpLadderPanel.swift, App/PlayNodeDetailView.swift, App/PlayRecoveryViews.swift, App/PlayRetentionLayer.swift, App/PlayRewardBadgeViews.swift, App/PlayRouteMapView.swift, App/PlaySessionView.swift, App/PlayTaskSummaryView.swift, Resources/Localizable.xcstrings, Resources/PlayBranchHistory.xcstrings, Resources/PlayRecovery.xcstrings, Tests/AppUnitTests/PremergeScreensViewModelTests.swift, Tests/ContractChecks/test_games_play_finish_1226.py (new), Tests/ContractChecks/test_play_route_map_camera.py
- Commits: c35b7f9ce Play finish, map, help and recovery pages: no dead button, no false state, readable at the largest text
- Proposal: QUESTION
- Faults / questions:
  1. [CERTAIN] App/PlayRecoveryViews.swift:132 and App/PlayTaskSummaryView.swift:165 — wrong-answer refusal (`refusal.answerWrong`) on an English page: the server/author message is shown raw, so a Chinese server sentence still appears on the English page. Every other refusal now goes through PlayServerText.shown. Lead decides whether author answer text counts as a "server sentence" — Smallest repair: use PlayServerText.shown(refusal.message, locale:) for both branches (the English fallback line already exists).
  2. [CERTAIN] App/PlayNodeDetailView.swift:235-237 — read-only page (`!model.reader.supportsAnswerSubmission`) with availability arrivalRequired / unsupported / advancedRequired / branchReadOnly / missingQuestion / mediaUnavailable: the new branch catches them first and shows "Do this task on the play page" in place of the old availability.detailKey reason (e.g. missing question, media unavailable), and the play page cannot do those either — Smallest repair: add `availability.canAnswer` to the read-only branch condition, so the other states keep their detailKey line.
  3. [CERTAIN] App/PlayRecoveryViews.swift:15-18 (PlayServerText.lockReason) — English page, server lock reason in Chinese: shown() returns nil and the function returns nil. It does not fall back to "our own line" as its doc comment says. PlayNodeDetailView.swift:127 then shows no lock reason at all (PlaySessionView/PlayTaskSummaryView have their own fallbacks) — Smallest repair: when shown(sent) is nil, return the own generic "finish the earlier stop first" line (copy.t) instead of nil.
  4. [LIKELY] App/PlayRetentionLayer.swift:72 — line touched by this PR keeps `.foregroundStyle(.orange)` on the car icon (and :85 sparkles). Orange is not black/white/grey and this is not an error. It was already there before the PR, but the line was rewritten — Smallest repair: CYColor.textSecondary.
  5. [LIKELY] App/PlayRouteMapView.swift:110-125 vs :157/:176 — the route-action read-back section is now DEBUG-only, but Release still sends GET /api/play/route-action (readThisAction on .task and on 刷新), and nothing shows the result. That is a request with no visible use — Smallest repair: put the readThisAction calls (or the .task) inside the same #if DEBUG.
- Tests that must be green: Tests/ContractChecks/test_games_play_finish_1226.py (22 with route-map camera: green on an exported head), test_play_route_map_camera.py, test_play_branch_history.py, test_branch_history_fixture_handshake.py; PremergeScreensViewModelTests.testServerReasonStaysInChineseAndGivesWayInEnglish (Swift, not run). I ran every Tests/ContractChecks file except test_xcode_cloud_ci_scripts on an export of the head and on one of the base: the same 297 FAIL/ERROR lines at both, so this PR turns no check red.
- Lead should look at: App/PlayNodeDetailView.swift:235, App/PlayRecoveryViews.swift:15, App/PlayRecoveryViews.swift:132, App/PlayTaskSummaryView.swift:165, App/PlayRouteMapView.swift:110, App/NativeR2/Games/NativeGameHintSheet.swift:66-80 (sheet close stays on the right, .confirmationAction; this predates the PR)
- Shared with other PRs: Resources/Localizable.xcstrings — 1326, 1327, 1329, 1339, 1345. These are different keys: compared key by key from the merge-base, none of the 27 keys 1335 changes or deletes is changed by any of those PRs, so no same entry. 1335 keys: changed play.answer.readOnly, playBadge.ambiguous, playBadge.confirmed, playBadge.incomplete, playBadge.locked, playBadge.missing, playBadge.receipt, playBadge.unavailable, playRoute.explanation, playRoute.hideMap, playRoute.noCoordinates, playRoute.noCurrent, playRoute.openHint, playRoute.unavailable, playRouteCamera.choose, playRouteCamera.current, playRouteCamera.hideControls, playRouteCamera.issue.missingCoordinates, playRouteCamera.issue.unsupportedExtent, playRouteCamera.overview, playRouteCamera.preview, playRouteCamera.showControls, playRouteCamera.title; deleted playBadge.code, playBadge.notIssuanceProof, playBadge.readbackHint, playRoute.back; none added (new keys pack.kind.image/audio/video/file are in PlayRecovery.xcstrings). No code or test references the deleted keys.

## PR 1336
- Head: 6834a10b459d3e4c4bf96e83569bdb938e61a1fb  (branch pr/1336)
- Base: origin/ui/batch-1222-b32 at 915faa21f
- Size: 7 files, +387 −44
- Files: App/CheinDataL04CityCodeLive.swift, CheinUI/Sources/L04Passport/CityStampPage.swift, CheinUI/Sources/L04Passport/L04CityStampCamera.swift, CheinUI/Sources/L04Passport/ToolsPages.swift, CheinUI/Tests/L04PassportTests/CityStampNoteTests.swift, CheinUI/Tests/L04PassportTests/ToolsLiveFaultTests.swift (new), Tests/ContractChecks/test_allin06_city_code_1226.py (new)
- Commits:
  - 6834a10b4 tests: the export guard ends where the page ends
  - 095e46bb5 export: a failed part can be read again, 重试 asks again
  - 810e23e29 export: one prepare at a time, with the wait shown
  - a5b6db8ac export: the page works after signing in from it
  - cb82e7f38 goals: a hand-picked date turns the period chip off
  - 4723a076a goals: cancel and retry sent once, only for the chosen goal
  - b485ed2de goals: form stays open while the list is read, over real goals only
  - 05223beb1 goals: leaving during the read no longer locks the goals
  - 18cab1fc5 anniversary: a late next page never lands under another day
  - 9e8e8c121 monthly recap, anniversary: a record without a title is named
  - e07fe141a citynode-code: an expired answer offers 重试
  - 67d7e6b8d city-stamp: note limit is the server's
  - 4fe53341a city-stamp: no stock photo on a live ticket without a picture
  - ec685a9f7 city-stamp: Photos refused opens the permission question
  - d116afe65 city-stamp: camera refused shows the permission state
  - a99a29d7e city-stamp: camera close returns to the written note
- Proposal: QUESTION
- Faults / questions:
  1. [LIKELY] CheinUI/Sources/L04Passport/ToolsPages.swift:1517 (ExportPage.apply, `.failed(let message)`) — English page, refused prepare: new code says the message as CheinCopy(zh: message, en: message). For `.rejected(message)` the App adapter (App/CheinDataL04PassportLive.swift:503 describe) passes the server's own sentence, so a Chinese server sentence is shown on the English page. Unread: what language the server sends — Smallest repair: say the message only when lang == .zh, else L04Copy.exportNotReady (or keep the banner alone).
  2. [LIKELY] ask in private — CheinUI/Sources/L04Passport/ToolsPages.swift
- Tests that must be green: CheinUI L04PassportTests: cityStampNoteStopsAtTheServerLimit, ToolsLiveFaultTests (all 13, incl. goalsReadOutlivesItsPageAndIsShared, exportFailingHalfWayCanGoOn); Tests/ContractChecks/test_allin06_city_code_1226.py (green on an exported head). The 11 contract checks that reference L04 sources are green at base and head.
- Lead should look at: CheinUI/Sources/L04Passport/ToolsPages.swift:1517, ToolsPages.swift:1046, ToolsPages.swift:1776-1779 (read that is not cancelled with the page: a dropped `.ready` of the passport-file path, where passportExport is cleared in App/CheinDataL04PassportLive.swift:359, is lost if the page goes away in that step; narrow), App/CheinDataL04CityCodeLive.swift:50 (checked: on a normal expiry issue() sets .loading without a suspension in between, so no failed flash)
- Shared with other PRs: none (no file in common with 1326, 1327, 1329, 1335, 1339, 1345)

## PR 1338
- Head: a237bfc40862c214ce97c359eedc08e454c98c4e  (branch ui/allin-07-albums-1226; read once as fetched, still being worked on)
- Base: origin/ui/batch-1222-b32 at 915faa21f
- Size: 7 files, +358 −54
- Files: CheinUI/Sources/L05Journey/{AlbumBadges,AlbumKit,AlbumObjects,AlbumStamps,L05JourneyCamera}.swift, CheinUI/Tests/L05JourneyTests/AlbumLiveTests.swift (new), Tests/ContractChecks/test_albums_live_1226.py (new)
- Commits:
  - 83379c1aa stamp-camera: leaving the page no longer cuts off the save
  - ce570c4bd stamp-camera: no shutter where the camera is closed
  - 1c61f19ab stamp-camera: a refused camera permission is answered on the page
  - e4bcc6afd stamp-album: reading the next page keeps the player's place
  - ae870681c stamp-album: a first page of hidden stamps is not an empty album
  - 729483b40 stamp-album: a stamp without a picture shows no sample photo
  - 68d055388 stamp-album: an open stamp without a date starts with no dot
  - 79fb656ec badge wall and albums: loading before the first answer, not empty
  - feb7e609a object-cards: a failed read can be tried again
  - 7c46c1aab object-cards: every card of a full album lies in the pile
  - c67244f8d badge-3d: a badge picture that does not load falls back to its pin
  - 441bda3fd stamp-camera: the camera notes grow with the largest text
  - 5e11ed3af badge wall and albums: tests for the repairs
  - a237bfc40 object-cards: retry in the form the lane already uses
- Proposal: OK
- Faults / questions: none verified. Notes from reading (not faults):
  - AlbumStamps.swift:802 — `L05StampSave` is held in State, so it lives only as long as this page's view identity. The comment "it outlives the page" holds only for a redraw or the page reappearing in place. If the page is popped and pushed again while a save is still running, a new instance starts with running = false. A second send cannot happen there because `photo` is also new and nil (armSave returns to `normal`). The old task then writes `state` through the binding.
  - AlbumBadges.swift:603 — the 3D front now draws `L05AlbPin`, so a locked badge on p3-badge-3d gets grayscale and 0.55 opacity, as it already does on the wall and the sheet. Before, the 3D page did not dim it. This is a visible change the commit does not mention.
  - AlbumStamps.swift:284-304 — the hidden-page skip stops after 20 pages (`most`). A first read that hits the cap with `hasMore` still true shows `empty` (还没有邮票). This is bounded on purpose and tested (aRepeatedEmptyStampPageEnds).
  - Checked and fine: the `L05JourneyCameraAccess` enum has a new `undecided` case, and no other switch over it exists (git grep). `L05AlbPerf(picture:)` is now optional; its only callers are the 2 in AlbumStamps, both `stamp.remote`. Samples never reach the collage. `CheinPicturePlaceholder(.noAddress, fill:ink:)` exists in CheinAssets, which AlbumKit imports. The `L05Status` labels detail/actionTitle/action match. Existing contract checks that read these files still hold: test_badge_wall_pins_1225, test_dead_ends_frame_28, test_lane_back_1224 (`.cheinSystemSwipeBack(openStamp != nil ? false : nil)` is kept), test_one_bar_1224 (one CheinGlassClose), test_native_d_b_1224, test_kit_29_1224, test_largest_text_ui1_1225, test_pictures_28_1224.
- Tests that must be green: L05JourneyTests/AlbumLiveTests.swift (anAlbumPageIsLoadingUntilItHasRead, hiddenStampPagesAreSkipped, aStampPageWithStampsOrAFailureEndsTheRead, aRepeatedEmptyStampPageEnds, anOpenStampWithoutADateStartsWithTheAction, aLiveStampWithoutAPictureHasNone, everyCardLiesInsideThePile, cameraFaults, aCityMedalShowsItsPictureOrTheDisc); Tests/ContractChecks/test_albums_live_1226.py, test_badge_wall_pins_1225.py, test_dead_ends_frame_28.py, test_lane_back_1224.py, test_one_bar_1224.py, test_native_d_b_1224.py, test_kit_29_1224.py, test_largest_text_ui1_1225.py, test_pictures_28_1224.py
- Lead should look at: AlbumStamps.swift:763-799 (live save task no longer cancellable; `onScreen` decides back vs normal), AlbumStamps.swift:713-731 (permission ask before picker), AlbumStamps.swift:39 (collage identity), AlbumBadges.swift:597-607 (3D front via L05AlbPin)
- Shared with other PRs: none among 1338/1339/1340 (1340 touches other L05Journey files: Chrome.swift, L05JourneyData.swift, not these)

## PR 1339
- Head: 3f382f997a84ec5520a9ea750c393f827a9aa014  (branch ui/games-play-story-1226; read once as fetched, still being worked on)
- Base: origin/ui/batch-1222-b32 at 915faa21f
- Size: 4 files, +212 −87
- Files: App/ChapterStoryView.swift, App/NativeR2/Story/NR2StoryReaderParts.swift, Resources/Localizable.xcstrings, Tests/ContractChecks/test_games_play_story_1226.py (new)
- Commits:
  - 3f382f997 Story chapters: a tapped clip plays, honest loading, offline and failed states, largest text
- Proposal: QUESTION
- Faults / questions:
  1. [LIKELY] App/ChapterStoryView.swift:1103-1107 (failureDetail). Case: a refused read (`.rejected(_, message)`) on the Chinese page. The server sentence is shown through `PlayerSafeMessage.display` (Core/PlayerSafeMessage.swift:9), which lets through up to 120 characters. The rule allows at most 80. This PR adds this new place where a server sentence is shown; the helper itself predates it. — Smallest repair: `if let reason, reason.count <= 80` before returning it, otherwise fall back to `playx.error.mp`.
  2. [LIKELY] Resources/Localizable.xcstrings key `chapterStory.discard`. Only the English value changed ("Discard local input" → "Leave without submitting"); zh-Hans stays 放弃未提交内容. The key is also the confirm title of the NPC editor's discard modal (App/ProjectEditFlowParity.swift:218), where nothing is "submitted": that screen saves. — Smallest repair: give the chapter sheet its own key (or keep the old English), so the editor's confirm keeps its wording.
  - Notes, not faults:
    - ChapterStoryView.swift:1136. `active` now needs `audioState == .playing`, and `audioState` is fed only by NR2MiniAudioPlayer, which is mounted only when `NativeR2Flags.storyFlow` is on (:604). With the flag off (r1), the in-text clip button never shows its pause or active look. Before, it marked the selected clip.
    - ChapterStoryView.swift:1068-1071. The offline check reads `SharedNetworkReachabilityState.shared.isOnline`, which is not observed. The page does not switch between offline and failed by itself when the network comes back. Retry still reloads.
    - ChapterStoryView.swift:1505-1514. Phases `.needsReadback` and `.unknown` map to `.unavailable`: lock icon, 这一章暂时读不到, 刷新. This holds only while no chapter can be drawn.
    - Checked and fine: `ChapterMissingState.resolve` covers all 8 cases of `PlayExperienceCoordinator.Phase` (Core/PlayExperienceCoordinator.swift:218). The CYEmptyState labels and their order (detail, detailVerbatim, actionTitle, actionIdentifier, kind, action) match App/DesignSystem/CYStates.swift:28-39, and the `CYStateKind` cases .offline and .failure exist. `PlayExperienceError.rejected(Int, String?)` and `.staleSession` exist and are Equatable. `route?.lockReasons` is `[Int: String]`. Every key the code uses exists in the strings: playx.session.changed, playx.error.mp, offline.recovery.headline, platform.audio.failed/gated/pause, chapterStory.return, playRoute.unnamedStop, playx.refresh. chapterStory.lockedStop is in PlayFullStory.xcstrings. The zoom sheet close moved to `.cancellationAction` (left). In the mini player, the tap goes through the reader's `selectAudio`, which bumps `audioPlayRequest`, then `ClipRequest` selects the new source before `startOrReview`. The consent prompt before the first clip stays.
- Tests that must be green: Tests/ContractChecks/test_games_play_story_1226.py (9 tests pass on the head copy). I ran the 436 contract-check files that name these files, the strings file, or glob App, on base and on the head (python, on a git-archive copy). Results are identical apart from the new file. Failures already red on base: test_chapter_audio_current_selection::test_source_content_and_original_disabled_host_are_preserved, test_community_media_integration (3), test_design_system_component_contracts (2), test_play_gameplay_mode_separation (6).
- Lead should look at: App/ChapterStoryView.swift:948-949 (server lock reason only in Chinese), :1068-1107, :1136-1153, :1505-1514; App/NativeR2/Story/NR2StoryReaderParts.swift:334 (toggle disabled while gated), :376-380 (ClipRequest), :218 (footer now chapterStory.return); App/ProjectEditFlowParity.swift:218
- Shared with other PRs: Resources/Localizable.xcstrings — 1326, 1327, 1329, 1335, 1345 also change it. The keys 1339 changes (none added) are `chapterStory.album.caption %@ %lld`, `chapterStory.discard` (en only), `chapterStory.discardBody` and `chapterStory.unavailable.detail`. A JSON diff of each PR head against its merge-base shows that none of 1326 (15 keys), 1327 (14), 1329 (1), 1335 (27) or 1345 (5) changes any of these 4 keys. The file is shared, but no key is.

## PR 1340
- Head: ebdfe094b9db1cbacf34c441da85b2e859c61e72  (branch ui/allin-08-report-1226; read once as fetched, still being worked on)
- Base: origin/ui/batch-1222-b32 at 915faa21f
- Size: 13 files, +382 −26
- Files: App/CheinDataL05JourneyInviteLive.swift, App/CheinDataL05JourneyLive.swift, App/PlayerJourneyReadBindings.swift, CheinUI/Sources/L05Journey/{Chrome,JourneyLandingLive,JourneyPromo,JourneyReport,JourneyReportData,JourneyXmas,L05JourneyData}.swift, CheinUI/Tests/L05JourneyTests/JourneyReportLiveTests.swift, Tests/AppUnitTests/PlayerJourneyProductionTests.swift, Tests/ContractChecks/test_journey_live_account_1226.py (new)
- Commits:
  - c85684c0c landing: read the invitation again once the saved sign-in is back
  - af4fee2fd landing: a claim answered 401 leads to sign-in, not to a dead end
  - c4a66a269 landing: another account never gets the last account's open claim
  - 467c479ad landing: 先逛逛 first opens the home tab
  - 75cca4cd8 landing: an ended sign-in no longer blocks the invitation read
  - de61730e8 report: never stays on loading or on sign-in when the account changes
  - 1dc439193 report: the result opens also without a share link
  - a438ff91e report: a run that has not started offers refresh, not share
  - 62cdb1b5c report: read the account count through one property
  - b4d4b8d51 promo: read again when the account changes, never show the answer of the one before
  - a54dcb273 promo: every sale and link row has its own id
  - a297f230a xmas: loading until the server says a hunt topic is published
  - 2f523b501 xmas: a read stopped by leaving the page is no failure
  - a8e6bf3c3 journey pages: no success feel before the server answered
  - bbbf0232b journey pages: a message leaves by itself
  - 2aca13b34 tests: account change, ended sign-in, a report opened early, journey page wiring
  - ebdfe094b tests: the landing session tests live in the existing class
- Proposal: QUESTION
- Faults / questions:
  1. [LIKELY] ask in private — App/CheinDataL05JourneyInviteLive.swift
  2. [LIKELY] CheinUI/Sources/L05Journey/Chrome.swift:513. `if CheinData.samplesAllowed { done += 1 }` uses the samples switch as its test for "not live". A Debug build that runs on live data still plays the success feel before the server answers. This only matters if samplesAllowed is true in Debug. Release is fine. — Smallest repair: test for live data (for example pass `live: Bool` in from the page) instead of samplesAllowed.
  - Checked and fine: the protocol additions `l05AccountEpoch` and `journeyReportAccountEpoch` come with default extensions, so the fakes and stubs (JourneyReportStub, Contract.swift fakes) compile. Both live classes are now Observable, and their weak `session` is ObservationIgnored. `expireIfMatching(error:stamp:credential:)` exists, and its credential == token check keeps a stale 401 from ending a newer sign-in. A 401 on the anonymous read re-reads as a guest only when expiry cleared the token, otherwise it goes to `.failed` (PlayerJourneyReadBindings.swift:414), so there is no loop. `cheinRootTab` has the signature (String, String?, CheinCopy?). `JourneyReportLive.result/finished/legacy` are var and `Result.notStarted` exists. In JourneyReport the cta does not show a dead 分享: ShareLink only appears with a shareURL.
- Tests that must be green: Tests/AppUnitTests/PlayerJourneyProductionTests (testAClaimAnswered401KeepsTheButtonAndEndsTheSignIn, testAReadAnswered401GoesOutAgainAsAGuest, testOnlyALandingWithoutAClaimIsReadAgainForTheAccount); L05JourneyTests/JourneyReportLiveTests (liveReportOpenedBeforeThePlayOffersRefreshNotShare, aProviderWithoutAccountChangesCountsNone, the existing state checks at :159-161); Tests/ContractChecks/test_journey_live_account_1226.py. I ran the 37 contract-check files that name the touched files on base and on the head (python, on a git-archive copy). Results are identical apart from the new file, which passes 10/10.
- Lead should look at: App/CheinDataL05JourneyInviteLive.swift:59, :98-109, :141; App/PlayerJourneyReadBindings.swift:311-316, :408-416; CheinUI/Sources/L05Journey/JourneyReport.swift:384-386 and :477-480 (accountLeft); Chrome.swift:513, :918-921 (toast auto-dismiss after CheinUndo.window / 2)
- Shared with other PRs: none among 1338/1339/1340. The L05Journey files here are different files from 1338's, and 1340 does not touch Localizable.xcstrings.

## PR 1341
- Head: 5c5d751f28b7c23dd787e1547669acbc8fbf5b5a  (branch pr/1341)
- Base: origin/ui/batch-1222-b32 at 915faa21f
- Size: 12 files, +365 −66
- Files: App/CheinDataL16GrowthLive.swift, L16Growth/{AppealPage, ComplaintPage, GrowthPages, InvitePage, L16Chrome, L16Data, L16GrowthData, L16LiveMap, ReportPages}.swift, CheinUI/Tests/L16GrowthTests/LiveTruthTests.swift, Tests/ContractChecks/test_growth_live_1226.py
- Commits:
  - c9e02e155 Growth pages: a read cut off by a new session ends with a retry, not endless loading
  - e5cf14ce0 Complaint: retry after a refused read reads again
  - 8cabc3958 Complaint: no follow-up form without an event
  - d732e81bc Complaint: an unknown result offers no second send
  - 24249ccfc Complaint: leaving the page does not cut the sending off; coming back does not cover its result
  - 36f67f1c9 Complaint: a progress list that could not be read says so
  - c8ad78265 Growth: an unread record is not a new player with zeros
  - 7c10d24f4 Growth and leaderboard: a refused read drops the account before
  - c076b4930 Appeals: no 正常 before the server has said it
  - 152d7aef3 Invite: paid people and points count the whole ledger
  - 4da10ddbe Invite and appeals: the day on the phone's clock
  - 8b4c75173 My reports: 处理中 / 已有结论 look through every report
  - 064404363 My reports: no made-up 其他 for an unread reason
  - b12e7cd57 Report: a tab change neither cuts the report off nor sends it twice
  - 5c5d751f2 Report: no button to a history this account cannot read
- Proposal: FAULT
- Faults / questions:
  1. [CERTAIN] CheinUI/Sources/L16Growth/ComplaintPage.swift:439 — unknown result (`.pending`, line 140-144): the banner now hides 重试 (line 314), but phase is "failed", the form keeps topic/reason/contact (only cleared on success), so the form's own 提交投诉 button (shown whenever phase != "submitting", enabled by `ready`) is live and one tap sends the same complaint a second time. Commit d732e81bc's promise is not kept. — Smallest repair: also gate the form button on `!livePending` (e.g. `enabled: ready && !livePending`), or clear livePending only when a field is edited.
- Tests that must be green: L16GrowthTests (LiveTruthTests: onlyAReadEmptyRecordIsANewPlayer, invitePaidCountIsTheWholeLedger, aReportWithoutAReasonNamesNone; Contract.swift), Tests/CoreTests ProfileInviteHistoryPageReadyTests / ProfileInviteRewardReviewTests / SocialAccountTests; contract checks test_growth_live_1226.py, test_badge_category_words_1225.py, test_dead_ends_account_1224.py, test_growth_badges_1225.py, test_growth_not_open_state.py, test_kit_29_1224.py, test_native_d_b_1224.py, test_pictures_27c.py, test_player_release_gate.py, test_profile_post_time_1225.py, test_u3_notification_taps.py (all 11 run green on an export of the PR head; the full ContractChecks suite was not run). No existing contract check pins a removed string.
- Lead should look at: ComplaintPage.swift:83 (a page in "failed" never reads again when it comes back, by design), ComplaintPage.swift:269-281 (send in an unstructured Task), ComplaintPage.swift:314, ComplaintPage.swift:439, ReportPages.swift:1008-1016 (`sending` guard), App/CheinDataL16GrowthLive.swift:32 (interrupted), App/CheinDataL16GrowthLive.swift:199-205 (ledger count = distinct rewarded invitee ids), L16Chrome.swift:1521
- Shared with other PRs: none

## PR 1344
- Head: 0d0827f7cca7a4e69cd9ec776840f1609a36cc3d  (branch pr/1344)
- Base: origin/ui/batch-1222-b32 at 915faa21f
- Size: 12 files, +924 −134
- Files: App/CheinDataL15AccountProfileLive.swift, L15Account/{AddressScreens, CropScreen, FollowListScreen, L15AccountProfileData, ParticipantPhone (new), ProfileEditScreen, UserProfileScreen}.swift, CheinUI/Tests/L15AccountTests/{CropWindowTests, NicknameRefusalTests, ParticipantPhoneTests}.swift (new), Tests/ContractChecks/test_allin_account_1226.py (new)
- Commits:
  - fc87aca25 follow-list: 加载更多 works again after a failed page
  - ab05f774c profile-edit: 探索作品 split by ; as the server joins them
  - afd2a993d profile-edit, crop: a save or upload is not broken off by leaving the page
  - b91d90819 address-edit: a participant save outlives its page; 重试保存 after a lost answer
  - 72856f950 address-edit: a participant deleted elsewhere says so
  - 909cfea49 address-edit, profile-edit: a late answer no longer closes the page below; 删除 sends once
  - 34ca3042b address-edit: US phone numbers of participants
  - 8eed0f178 address-edit: import the design module for the country names
  - 12ad758b9 profile-edit: a nickname that breaks the rules is no longer called taken
  - 37c480a77 profile-edit: 路线偏好 chosen on the page survive the way back
  - cfd648630 profile-edit: photos after 保存 are saved photos
  - 158fc3478 profile-edit: one photo at a time, no save while one is sent
  - b2051c45c profile-edit: 重试保存 after a lost answer reads the profile first
  - e07e95b9b profile-edit: 路线偏好 without categories offers a retry
  - 724f2b0fb crop: the window shows what is cut, also portrait and wide photos
  - 20197e465 follow-list: answers stay in their tab, fresh reads win, numbers follow
  - 7e64d6b9f follow-list, address-list: a search without a match and a row tap answer
  - 0d0827f7c user-profile: own posts past the first page, fresh follow state after 解除拉黑
- Proposal: QUESTION
- Faults / questions:
  1. [LIKELY] CheinUI/Sources/L15Account/AddressScreens.swift:698 — the save is answered .done while the form is in the stack but not on screen (presence.left() runs on any onDisappear, e.g. a page pushed on top or another tab): the page no longer goes back, phase stays as it was, saving=false, the same name/phone stay in the form and openCreate was cleared on success, so the next 保存 on a new participant (no id) prepares a fresh create = a second participant. Same at :757 for 删除 (the deleted row's form stays, 删除 stays live). Whether this app's account pages get onDisappear without being popped is not verified. — Smallest repair: on .done while not on screen, remember it (e.g. `closeOnReturn = true`) and call hub.back() in onAppear; or set a finished phase that has no 保存/删除.
  2. [LIKELY] CheinUI/Sources/L15Account/AddressScreens.swift:495 (with ParticipantPhone.swift) — a new 国家或地区 picker and US (+1) participant numbers are new behaviour, not a fix. Core already accepts +1 (Core/ParticipantForm.swift:30), but the brief says "no new feature". — Lead to decide: keep, or split it into its own PR.
  3. [LIKELY] CheinUI/Sources/L15Account/L15AccountProfileData.swift:278 — `.nameRefused(taken: false, message:)` shows the server's own sentence as `C(message, message)`, so it also appears on the English page, with no length cap. This copies the existing `.rejected` line (:274), so the pattern is older, but this is a new case. — Smallest repair: on en, use the fixed "This nickname doesn't meet the rules."; keep the server text only for zh, capped at 80.
- Tests that must be green: L15AccountTests CropWindowTests (aPortraitPhotoReachesItsTop, aLandscapePhotoNeverLeavesTheWindow, aWidePhotoFillsTheWindow, thePhotoIsNotShownLargerThanItIsCut), NicknameRefusalTests (onlyATakenMessageSaysTaken, aRefusedNameKeepsTheServersReason), ParticipantPhoneTests (all 6), L15AccountTests/Contract.swift; contract checks test_allin_account_1226.py, test_dead_ends_account_1224.py, test_kit_29_1224.py, test_native_d_b_1224.py, test_pictures_27c.py, test_profile_post_time_1225.py, test_crash_reports.py, test_player_release_gate.py (all green on an export of the PR head). test_i03_notification_blacklist_closeout.py has 1 failure (testSettingsIncludesIndependentOSAndExistingServiceEntries). It fails the same way on the 1341 head, and this PR does not touch that settings source, so it fails already on base and is not caused by 1344. The new enum case `.nameRefused` is handled in every switch over L15AWriteResult I found (CropScreen.swift:547, L15ALive.copy, ProfileKitForm uses default). The App does not switch over it outside the adapter.
- Lead should look at: App/CheinDataL15AccountProfileLive.swift:171 (inOrder chain: every profile read, save and upload runs one after another, in unstructured tasks), :228 (locked save: re-read, then retireMedia), :389/:403 (cancelPhoto / discardStagedPhotos do nothing silently while an upload runs; ProfileEditScreen.swift:617 relies on discard after an account change), :524 (toTheEnd), AddressScreens.swift:429 (`.task(id: saving)` runs again when the page comes back while saving is still true, and now the write is no longer cancelled), FollowListScreen.swift:123 (clears the shared hub.following for every row read), UserProfileScreen.swift:147/182 (own posts now through memberPosts with viewerID)
- Shared with other PRs: none

## PR 1345
- Head: 23fe95f65ea21e57727fd2431d1d849b1097d145  (branch ui/games-play-orient-1226)
- Base: origin/ui/batch-1222-b32 at 915faa21f8
- Size: 9 files, +284 −83
- Files: App/NativeR2/CityOrientation/{CityOrientationFinishSummaryView, CityOrientationHintSheet, CityOrientationLocationObserver, CityOrientationPunchSheet, CityOrientationRunView, CityOrientationTeamLobbyView}.swift, Resources/Localizable.xcstrings, Tests/AppUnitTests/PlayRewardBadgeViewTests.swift, Tests/ContractChecks/test_games_orient_1226.py
- Commits: 23fe95f65 City orientation pages: honest states, no dead ends, largest text and VoiceOver (commit says "Not compiled on this machine")
- Proposal: FAULT
- Faults / questions:
  1. [CERTAIN] App/NativeR2/CityOrientation/CityOrientationRunView.swift:785 — CityOrientationNavigateRow adds `.buttonStyle(.borderless)`. tools/check_design_lint.py (G11 "system button style", run in .github/workflows/ios-ci.yml:143) counts it; CityOrientationRunView.swift has no entry in tools/design_lint_baseline.json (allowed 0), so the lint goes red — Smallest repair: use `.buttonStyle(.plain)` or `.cy(.link)` on the two buttons instead of `.borderless`.
  2. [LIKELY] App/NativeR2/CityOrientation/CityOrientationPunchSheet.swift:219 — the new `else if model.snapshot == nil` skeleton covers every nil snapshot, not just loading. PlayExperienceCoordinator.load() (Core/PlayExperienceCoordinator.swift:349 on) sets snapshot = nil first and puts the last good read back only when offline. So a refresh from the new refreshButton that fails with 5xx or a refusal, or a stale session or account change, leaves the stop sheet on a loading skeleton for good: no error, no retry, no 刷新失败，请重试. I did not read whether the parent closes the sheet in that case — Smallest repair: show the skeleton only while `model.phase == .loading`, otherwise a failed state with a retry.
  3. [LIKELY] App/NativeR2/CityOrientation/CityOrientationPunchSheet.swift:785 — CityOrientationServerLine.lockReason shows the server lock reason as-is on the Chinese page (snapshot.lockReason). It has no Chinese/code/length filter, so an upper-snake code or an English text is shown. The same path is used by RunView. Line 790 filters rejections through PlayerSafeMessage.display, which allows up to 120 characters, not the 80 the rule sets — Smallest repair: pass the server lock reason through PlayerSafeMessage.display too, and cap at 80 for this page.
  4. [LIKELY] App/NativeR2/CityOrientation/CityOrientationPunchSheet.swift:517 — `!location.isHeld` always returns "locationOffNoCode" (定位未开启). That covers permission granted but not yet started or in the background, and it also drops the "· 可扫码" variant for stops with station codes, which the denied branch keeps — Smallest repair: return `hasStationCodes ? locationOff : locationOffNoCode` here too, and only when access is not granted.
  5. [LIKELY] App/NativeR2/CityOrientation/CityOrientationTeamLobbyView.swift:275 — `myTeam != nil` with no detail shows 加载失败 + retry even when loadDetail(requireMembership: true) was refused (not a member any more). The refusal reason only reaches TeamNotice, if anywhere; I did not read the TeamNotice copy — Smallest repair: show the failed state only when coordinator.messageKey shows a failed read, not a refusal.
- Strings keys (Resources/Localizable.xcstrings): removed nativeR2.city.lobby.joinFooter and nativeR2.city.lobby.noTeamDetail (no Swift use left; only docs/port/strings/native-r2-city-orientation.json still lists them). Added nativeR2.city.lock.noSignal. Changed nativeR2.city.punch.photos %lld (zh 点击→轻点) and orientLobby.failed (en "Couldn’t load · Tap to retry"). None of these keys is changed by 1326, 1327, 1329, 1335 or 1339; I diffed the key sets as JSON per PR.
- Tests that must be green: CityOrientationPlaceFactsTests.testServerReasonIsShownInChineseOnly (Tests/AppUnitTests/PlayRewardBadgeViewTests.swift), Tests/ContractChecks/test_games_orient_1226.py, tools/check_design_lint.py (red now, see 1), test_wp11_session_location.py, test_live_stop_page_hosts.py, test_design_system_component_contracts.py (RunView allowance 1). No test covers fault 2 or the signalLost timer.
- Lead should look at: CityOrientationRunView.swift:785, CityOrientationPunchSheet.swift:219, :517, :785-792, CityOrientationTeamLobbyView.swift:275, CityOrientationLocationObserver.swift:149-157
- Shared with other PRs: Resources/Localizable.xcstrings — 1326, 1327, 1329, 1335, 1339; same keys no (different keys, so they can merge text-wise, but expect hunk conflicts in this large file). No other shared file per overlap list.

## PR 1349
- Head: 05569d7f34756bb75130832756d4e3b51582bde2  (branch ui/games-play-tests-1226)
- Base: origin/ui/batch-1222-b32 at 915faa21f8
- Size: 6 files, +350 −0
- Files: Questify.xcodeproj/project.pbxproj, Questify.xcodeproj/xcshareddata/xctestplans/QuestifyAppUnitTests-Shard02/03/04.xctestplan, Tests/AppUnitTests/NativeGameSparseTaskTests.swift (new), Tests/CoreTests/PlayKitSparseTaskTests.swift (new)
- Commits: 05569d7f3 Tests: every game can be started with a sparse task [skip ci]
- Proposal: QUESTION
- Faults / questions:
  1. [LIKELY] Tests/AppUnitTests/NativeGameSparseTaskTests.swift:1-307 — test-only PR, commit [skip ci], and :223 says "read from the code only, never seen to fail on a device or in a run". I checked these by reading: every initializer label, default and closure type it uses (PlayKitScreen memberwise with text/selected/answers/profileStep/nativePlacement in declaration order; the Jigsaw/Scratch/Compare/Barter/Mixer/Accusation kit inits; PlayKitAccusationWrite; PlayKitReviewRequest; Locale.pick; PlayAdvancedCoordinator, PlayExperienceService and APIConfiguration as used in NewFeatureViewsAndModelsTests). I could not check the runtime assertions on title/identifier/enabled for about 20 kinds, which read SwiftUI State/Environment outside a hierarchy — Smallest repair: run QuestifyAppUnitTests-Shard01 and CoreTests once before merge.
  2. [LIKELY] Tests/AppUnitTests/NativeGameSparseTaskTests.swift:155, :185, :224 — three XCTExpectFailure blocks pin product dead ends without fixing them. Slow task without daysLeft offers a claim the contract refuses ("no way on"). Scratch card hides its button on tap before the server has the reveal, so after a cancel nothing can send it. Mixer has no button until tracks load. These are "no dead button" faults in App/NativeR2/Games (NativeGameKitsC.swift scratch kit, the slow-task bottom action, NativeGameBarterMixerKits.swift). The expected-failure blocks only record them. :155 and :185 are strict, so the test goes red when someone fixes the bug — Smallest repair: lead decides between a fix PR and keeping the pins; at least keep these three listed as open faults.
  3. [LIKELY] Tests/AppUnitTests/NativeGameSparseTaskTests.swift:274, :277 — the published-button tests wait a fixed 300 ms after mounting a UIWindow, which can be slow or flaky on CI simulators — Smallest repair: poll until `all` is not empty, with a timeout.
- Checked: pbxproj IDs 554874ACAE4642DF94D8E021 and 6E8EB3817A8FA6DF2FF6A40D equal tools/generate_project.py ident() of the path and of "build:"+path. The new class is skipped in Shard02/03/04 and so runs only in Shard01, as tools/check_test_shards.py expects. No product code changes. URLs are example.test only; no personal data.
- Tests that must be green: NativeGameSparseTaskTests (all 15 funcs), PlayKitSparseTaskTests.testSmallestTaskTakesItsAnswerUntilItIsFinished, tools/check_test_shards.py, tools/tests/test_app_unit_target.py, tools/tests/test_xcode_cloud_plans.py
- Lead should look at: Tests/AppUnitTests/NativeGameSparseTaskTests.swift:150-158, :180-188, :219-229, :262-281
- Shared with other PRs: none (not in the overlap list)

## PR 1354
- Head: d6d6839900a790f689d0aa8c0985adb70e19981e  (branch ui/u3-allin2-inbox-1226)
- Base: origin/ui/batch-1222-b32 at 915faa21f8
- Size: 16 files, +387 −37
- Files: App/CheinDataL12PassesLive.swift, CheinUI/Sources/L01Frame/{U3ChannelLiveData, U3ChannelLivePage}.swift, CheinUI/Sources/L12Passes/{Copy, GiftScreen, L12PassesData, MarketScreen, OrderScreen, ParticipationDetailScreen, PassScreen}.swift, CheinUI/Tests/L01FrameTests/U3ChannelLiveTests.swift, CheinUI/Tests/L12PassesTests/PassTileTests.swift, Core/ChannelRedeemSource.swift, Tests/AppUnitTests/L12OwnedPassReadTests.swift, Tests/ContractChecks/test_u3_allin_market_1226.py, Tests/CoreTests/K60ChannelRedeemContractTests.swift
- Commits:
  - 1865f9652 market: refusals keep only a short Chinese server sentence
  - bae462d92 market-gift: no answer on redeem codes is not "unavailable"
  - bd7287cc4 channel: mark read, mute and delete without an answer are read back, not undone
  - 6921d1d71 redeem status: an HTTP 5xx or unreadable body is no answer, not closed
  - d6d683990 passes: sample flows that show success without a server are Debug only
  - (all [skip ci])
- Proposal: QUESTION
- Pass sale / sample data in Release (asked by lead): buy(points:), retryQuote, continuePay, submitRefund, simulateScan, saveEdits and the 撤回 success toast now sit inside #if DEBUG (PassScreen.swift:404-449, OrderScreen.swift:353-381, ParticipationDetailScreen.swift:604-627, MarketScreen.swift:101-104). In Release the app always registers L12PassesLive (App/CheinDataL12PassesLive.swift:14), so L12Live.data is non-nil. Each pass page then starts at "loading" for the default state "normal". PassScreen.loadLive then sets "not-open" because L12Live.passesSoldOnIOS = false (L12PassesData.swift:350), so the pay bar with buy is not drawn. The order dock (pay/refund) and the scan/edit rows are gated on feed == nil, and the sample gift list with 撤回 only shows when feed == nil; with live data those states only come from host/test states. Result: no pass sale is added. In Release I found no path to the sample buttons or sample success from the app's own routes. Only the CheinHost/test page states ("gift", "requote", "pending") would draw the sample rows, and there the buttons are now no-ops.
- Faults / questions:
  1. [LIKELY] CheinUI/Sources/L12Passes/GiftScreen.swift:278 (also PassScreen.swift:43) — every server refusal on the English page, and every non-Chinese or long one on the Chinese page, now reads the fixed lane line. In code mode that is codeBad "兑换码无效或已使用 / invalid or already used"; for a pass it is deviceBlock. So a refusal for another reason (rate limit, sign-in, closed) is shown with a reason it does not have. Neighbouring line :280 uses codeInvalid when no reason came, so the two lines differ for the same case — Smallest repair: use a neutral refusal line as fallback (the one :280 already uses).
  2. [LIKELY] CheinUI/Sources/L01Frame/U3ChannelLiveData.swift:388 and :406 — read-back after a false answer. A new message arriving before the list read makes a mark-read that the server applied look refused (unread > 0). The same happens to a delete, because "a new message brings it back" (row present). Both are undone and the page says 操作失败，请重试 — Smallest repair: for markRead compare against the last message id or time, not unread == 0; for remove treat a row with a newer last message as done.
  3. [LIKELY] Tests/ContractChecks/test_u3_allin_market_1226.py — no check pins commit d6d683990. Nothing fails if continuePay/submitRefund/buy/retryQuote/simulateScan/saveEdits or the 撤回 toast leave #if DEBUG again — Smallest repair: add a class asserting each of those bodies opens with `#if DEBUG`.
- Checked, no fault: U3ChannelLiveData protocol has no new requirement (fakes Script/ListOnly unchanged). The old Bool APIs markRead/setMuted/remove stay as wrappers, so the existing test aRefusedChangeIsPutBack still holds. U3ChannelLiveWrite.worst order: done < refused < unconfirmed < gone. The other ChannelRedeemSource.status callers (MPParityPassSession.swift:408, :548, PassMarketViews.swift:1715) use try?, so a 5xx gives the same result as before. L12Live.reason: Chinese only, at most 80 characters, no "exception"/"error", English always the fallback, which matches the rule. Test URLs use example.test only. No CheinDesign source change (tests only import it, with precedent in other targets).
- Tests that must be green: U3ChannelLiveTests (aRefusedChangeIsPutBack, noAnswerButTheListShowsTheChangeIsDone, noAnswerAndNoListIsNotConfirmed, aListThatStillHoldsTheRowSaysRefused, anotherPersonHearsNothingOfTheChange, severalRowsSayTheLeastCertainResult), PassTileTests refusalKeepsAChineseServerSentence / refusalWithoutAChineseSentenceReadsTheLaneLine, L12OwnedPassReadTests testRedeemStatus*, K60ChannelRedeemContractTests.testRedeemStatusWithoutAnAnswerThrowsAndAnAnswerIsKept, Tests/ContractChecks/test_u3_allin_market_1226.py
- Lead should look at: GiftScreen.swift:276-281, U3ChannelLiveData.swift:384-440, U3ChannelLivePage.swift:558-570, CheinDataL12PassesLive.swift:234-270, ChannelRedeemSource.swift:110-120
- Shared with other PRs: none (not in the overlap list)

## PR 1355
- Head: 7cbd0c1c47222fc99d9f93030b7b8961a8cb627e  (branch pr/1355)
- Base: origin/ui/batch-1222-b32 at 915faa21f8
- Size: 8 files, +270 −27
- Files: App/CheinDataL05JourneySeatsLive.swift, CheinUI/Sources/L05Journey/JourneySeatsLive.swift, CheinUI/Sources/L05Journey/JourneySettleLive.swift, CheinUI/Sources/L05Journey/ReportSettleKit.swift, CheinUI/Tests/L05JourneyTests/JourneySeatsLiveTests.swift, CheinUI/Tests/L05JourneyTests/JourneySettleLiveTests.swift, Tests/ContractChecks/test_journey_seats_live.py, Tests/ContractChecks/test_journey_settle_live.py
- Commits:
  - 9795d6275 journey-seats: a refused invitation or withdrawal no longer blocks the next one
  - c6310ccee journey-seats: the invite sheet no longer waits for ever or goes blank
  - 4850e0595 journey-seats: a refused or unclear hand-over reads the lobby again
  - ddf424738 journey-seats: another account never sees the last buyer's seats
  - f07a6e0b1 journey-seats: a pasted +86 number is no longer cut
  - d512011b5 journey-seats: back from another app the seats are read again
  - cf6383747 journey-seats: seat rows stack at the largest text
  - 1eab30650 journey-settle: a run that is not finished yet can be read again
  - 3f3783912 journey-settle: players who share a place are no longer dropped from the board
  - e2b0436e4 journey-settle: a refused photo permission says where to allow it
  - 83b5ee6b9 journey-settle: no way in to a leaderboard that cannot be read
  - 7cbd0c1c4 journey-settle: tabs and story card keep their text at the largest size
- Proposal: FAULT
- Faults / questions:
  1. [CERTAIN] CheinUI/Sources/L05Journey/JourneySettleLive.swift:114 and :209 (refreshResult) — failed pull on 这一局还没结束: run.l05Load() is PlayerJourneySettleModel.load(), which sets phase = .loading at once (App/PlayerJourneyReadBindings.swift, settle model load()). So while the pull runs, the page swaps to L05RptDetailSkeleton. When the read fails, phase = .failed(gone: false) and the page is replaced by 结算暂未加载 · 重新加载. The page is not kept and 刷新失败，请重试 is never said. This breaks the rule that a failed pull keeps the page. The same swap happens on return from background (:155 reload()), but that is not a pull. — Smallest repair: in refreshResult, remember that the run was .notFinished. If the read ends .failed, set toast = 刷新失败，请重试 and keep 这一局还没结束 on screen (e.g. a kept flag that blockedBody uses for .loading/.failed after a pull), or drop the pull and keep only the scene-phase reread.
  2. [LIKELY] CheinUI/Sources/L05Journey/JourneySettleLive.swift:758 — save failure when rendering fails (ImageRenderer gives nil): CheinPhotoSave.save returns false for both a render failure and refused access (CheinDesign/CheinShareTargets.swift, save). The toast now always says 没有保存，请在设置里允许添加到相册, even when access was granted. Other pages use the same kit pattern (L01PostFeed, L01RoamSettle, the seats invite sheet). — Smallest repair: none in this PR without a CheinDesign change. Lead to decide whether this is acceptable.
- Tests that must be green: L05JourneyTests (JourneySeatsLiveTests: aRefusalDoesNotStopTheNextInvitation, theInviteSheetNeverWaitsForNothing, aFailedRefreshKeepsTheLobby, the phone form test; JourneySettleLiveTests: aSharedPlaceKeepsBothPlayers, onlyAnUnfinishedRunCanBePulledAgain, noWayInToABoardThatCannotBeRead, periodOnlyForEveryone), Tests/ContractChecks/test_journey_seats_live.py, Tests/ContractChecks/test_journey_settle_live.py (renamed test_pull_to_refresh_only_on_the_board_and_an_unfinished_run still asserts count('.refreshable') == 1. That holds: the modifier holds the only .refreshable).
- Lead should look at: CheinUI/Sources/L05Journey/JourneySettleLive.swift:114, :150-156, :209-216; CheinUI/Sources/L05Journey/JourneySeatsLive.swift:224-231 (closesInvite also closes the sheet when + was tapped while another write held the gate, so l05Invite never ran), :282 (asksForLink now re-asks after a network-failure line; the source keeps the request id for an unknown answer per the adapter header), :314-326 (handedOver), :845 (limit 15); App/CheinDataL05JourneySeatsLive.swift:109-122 (unclearSeat)
- Shared with other PRs: none given

## PR 1356
- Head: 1987e5a8ccbabc5f3973acc77c3721dcde9a9231  (branch pr/1356)
- Base: origin/ui/batch-1222-b32 at 915faa21f8
- Size: 5 files, +233 −29
- Files: App/CheinDataL18TopicSendLive.swift, CheinUI/Sources/L18Publish/L18TopicPass.swift, CheinUI/Sources/L18Publish/L18TopicStoryWire.swift, CheinUI/Sources/L18Publish/TopicEditorScreen.swift, Tests/AppUnitTests/L18TopicSendLiveTests.swift
- Commits:
  - 051a5f03f Theme draft: after a save without an answer, the next save compares with the server's copy
  - d49559dea Theme editor: 放弃 keeps the copy of the last cloud save
  - 85f670884 Theme editor: the date sheets use today's date in China time
  - 597f8ed1c Theme editor: fork question and options are limited as the stored story is read back
  - 1987e5a8c Theme dates: the month arrow goes forward from an old date
- Proposal: QUESTION
- Faults / questions:
  1. [CERTAIN] CheinUI/Sources/L18Publish/TopicEditorScreen.swift:6665-6673, 6854, 6903, 6926, 7001 (liveCopySaved / 放弃), CheinUI/Sources/L18Publish/L18TopicPass.swift:46-62 (today, day(plus:)), CheinUI/Sources/L18Publish/L18TopicStoryWire.swift:257-277 (utf16 forkComplete, clipped), TopicEditorScreen.swift:5258-5293 and 6445-6492 (date sheets) — no test: only the first commit (the unsure mark and l18Reference) has tests in Tests/AppUnitTests/L18TopicSendLiveTests.swift. Four commits have none: 放弃 keeping the copy of the last cloud save, China-time today (including the year/month rollover in day(plus:)), the UTF-16 limits with an emoji at the cut, and the month arrow going forward from an old month. — Smallest repair: add unit tests for L18TopicPass.today(now:) near midnight UTC (the China date differs) and for day(2026,12,28,plus:7) → 2027-01-04. Add a test for L18TopicWire.clipped with an emoji at the limit, and one for forkComplete at 200/201 UTF-16 units.
  2. [CERTAIN] CheinUI/Sources/L18Publish/TopicEditorScreen.swift:6490-6492 — the new wheelToday was put between the doc comment of confirmWheelDate ("`date-ok` in zz-opt.js …") and that function. The comment now belongs to wheelToday. Cosmetic, no behaviour change. — Smallest repair: move wheelToday and its comment above line 6490.
  3. [LIKELY] ask in private — CheinUI/Sources/L18Publish/TopicEditorScreen.swift
- Compile reading: ProjectEditCoordinator.State has .unknown and isLocked is public (Core/ProjectEditCoordinator.swift:19, :106). L18TopicRowMemory is MainActor, so the new static Set matches `written`. Swift tuple `<` works for 3-tuples of Int. resolveStaleUpdate(now:) exists and is discardableResult. l18MemoryKey is an instance method and every call site is in an instance method. No problems found.
- Tests that must be green: Tests/AppUnitTests/L18TopicSendLiveTests.swift (aValueSetBackAfterASaveWithALostAnswerIsSentAgain, aLostAnswerTwiceStillComparesWithTheServer, theReferenceIsTheStoredCopyOnlyWhileAnOutcomeIsUnknown, anUpdateWithoutAnAnswerMarksTheTopicAndSettlingKeepsTheMark, anEditorWithAKnownOutcomeLeavesNoMark, plus the existing TopicSendVisit-based tests, whose save helper changed), CheinUI/Tests/L18PublishTests/L18TopicSendTests.swift. No contract check under Tests/ContractChecks matches the changed or removed strings (checked at base and head).
- Lead should look at: App/CheinDataL18TopicSendLive.swift:154-168, :316-317, :363, :443-446, :638-662 (unsure stays when the open settles to .acknowledged), :728-749, :881-886; TopicEditorScreen.swift:7000-7006
- Shared with other PRs: none given

## PR 1357
- Head: 38d5f20a226c3e0ad401e86cc093fd58ba3bc759  (branch pr/1357)
- Base: origin/ui/batch-1222-b32 at 915faa21f8
- Size: 6 files, +105 −19
- Files: App/CheinDataL08ClubsAdminLive.swift, CheinUI/Sources/L08Clubs/ClubForms.swift, CheinUI/Sources/L08Clubs/ClubRest.swift, CheinUI/Sources/L08Clubs/L08AdminBPages.swift, CheinUI/Sources/L08Clubs/L08RsKit.swift, CheinUI/Tests/L08ClubsTests/ClubMembersGroupTests.swift (new)
- Commits:
  - b22c03aa2 club-join-requests: rows wait for their review answer; a lost answer is no failure banner (from PR 1346)
  - b5a92dc20 club-badges, club-join-requests: Close asks before a typed badge or decline reason is lost (from PR 1346)
  - 28e37c2de club-create, club-apply: a step back keeps the live write's answer, no second club or application meanwhile (from PR 1346)
  - 4f067007b club-members group: tests for pull-to-refresh refusals and unconfirmed member writes (from PR 1346; this is the head of pr/1346)
  - 38d5f20a2 Club edit shows the saved values; club badges say what to do after a lost answer (only commit of its own)
- Stacking: pr/1346 (4f067007be0f388afd25169586efcc775b45fe8a) is an ancestor of pr/1357. Four of the five commits are PR 1346's. Only 38d5f20a2 is new (pr/1346..pr/1357: 4 files, +16 −5: AdminLive board, ClubEditPage.liveSave, ClubBadgesPage .loading, L08LiveClubEdit).
- Proposal: FAULT (raised from the reader's QUESTION: a CERTAIN item breaks a listed rule)
- Faults / questions:
  1. [CERTAIN] App/CheinDataL08ClubsAdminLive.swift:378 (board(_:)) — a badge operation is unresolved and its receipt read was refused, or the journal could not be read. Before this PR the notice was flow.operationMessage ?? pending. ClubBadgeManagementFlow.refresh sets operationMessage = message(error) for a failed receipt read: .forbidden 当前身份不能管理本俱乐部徽章, .stale 账号或页面已变化, .server(text), or .persistence 未能安全保存操作记录…请勿重复创建或颁发 (Core/ClubBadgeManagementFlow.swift:73, :108). The fixed line 上次操作的结果未确认，请刷新查看 now replaces every one of these, so a refusal loses its reason. — Smallest repair: use the fixed line only when operationMessage is nil, ClubBadgeManagementFailure.unknown.message, or the generic network text. Otherwise keep operationMessage.
  2. [LIKELY] App/CheinDataL08ClubsAdminLive.swift:377-378 — the new comment says the server has no read for an original badge request. If so, the receipt read fails on every refresh, flow.unresolved never empties, and canCreate stays false (Core/ClubBadgeManagementFlow.swift canCreate needs unresolved.isEmpty). The notice tells the owner to refresh, which then can never help: creating and granting stay blocked with no way forward. I did not verify the server side. — Smallest repair: lead to decide whether the copy should promise a refresh. Either make the line not ask for one, or confirm that the receipt route exists.
  3. [CERTAIN] own commit 38d5f20a2 — no test: L08LiveClubEdit rebuilds on `landed`, not `attempt` (L08AdminBPages.swift:39, :72-79). ClubEditPage.liveSave keeps saving on .done/.unknown (ClubForms.swift:3445-3449). ClubBadgesPage keeps the board on .loading (ClubRest.swift:893-896). The new notice text has no test either. ClubMembersGroupTests only covers PR 1346's L08JoinReview, L08Refresh and L08MembersCopy. — Smallest repair: none required. Optionally pull the saving rule out into a static function and test it like L08JoinReview.
- Checked, no fault: ClubEditPage takes no edit while saving (.allowsHitTesting(!saving), ClubForms.swift:3065). After .done/.unknown, live.reload() always runs. The rebuild then comes from landed += 1, or the page turns to its error/empty state, so it is never stuck. Close in L08RsSheetFrame now calls cheinRequestDismiss from cheinDirtyGuard. Only the badge sheet (ClubRest.swift:979) and the decline sheet (:2091) set it. The roster search sheet (L08RsKit.swift:515) has no guard and keeps onClose. There are no contract checks under Tests/ContractChecks for these L08 files, at base or head.
- Tests that must be green: CheinUI/Tests/L08ClubsTests/ClubMembersGroupTests.swift (joinReviewLostAnswerIsNoFailure, pullKeepsThePageOnlyForAConnectionOrServerFailure, memberWriteLostAnswerReadsAsNotConfirmed), the rest of L08ClubsTests
- Lead should look at: App/CheinDataL08ClubsAdminLive.swift:376-380; CheinUI/Sources/L08Clubs/ClubForms.swift:1694-1700, 1787-1797, 2524-2529, 2622-2632, 3445-3449; CheinUI/Sources/L08Clubs/L08AdminBPages.swift:36-39, 71-79; CheinUI/Sources/L08Clubs/ClubRest.swift:893-896, 1971-1999, 2087-2092; CheinUI/Sources/L08Clubs/L08RsKit.swift:709-759
- Shared with other PRs:
  - App/CheinDataL08ClubsAdminLive.swift — PR 1352 (head b6183ff8100c3545d1d9b318abdec2205ad2dc50). Same function: no. 1352 changes clubRoles(clubID:activityID:) around line 85 (settleUnconfirmed for role assignment/revocation). 1357 changes static board(_:) at line 378. git merge-tree pr/1352 pr/1357 merges cleanly: no conflict.
  - CheinUI/Sources/L08Clubs/ClubForms.swift, ClubRest.swift, L08RsKit.swift, CheinUI/Tests/L08ClubsTests/ClubMembersGroupTests.swift — PR 1346 (head 4f067007be0f388afd25169586efcc775b45fe8a). Same functions: yes, and they are the same commits. 1357 is stacked on 1346, so the 1346 changes to these files (ClubApplyPage/ClubCreatePage goBack and finishSubmit, ClubJoinRequestsPage liveReview/rows/sheet, L08RsSheetFrame close, the new test file) appear in 1357 byte for byte. Beyond them, 1357 adds ClubEditPage.liveSave in ClubForms.swift and ClubBadgesPage loadLive .loading in ClubRest.swift. Different functions from 1346's, and L08RsKit.swift and the test file have no further change. No conflict: git merge-tree pr/1346 pr/1357 is clean. Merge 1346 first, or merge 1357 alone and close 1346, since 1357 contains it.

## PR 1358
- Head: 33c170d6a945c6664d2cb58d98ea424687423dbb  (branch ui/u2-1226-activity)
- Base: origin/ui/batch-1222-b32 at 915faa21f8
- Size: 3 files, +31 −6
- Files: CheinUI/Sources/L18Publish/PublishActivityScreen.swift, CheinUI/Sources/L18Publish/PublishMapScreen.swift, CheinUI/Tests/L18PublishTests/L18ActivityGroupTests.swift (new)
- Commits:
  - 153edd5fb publish-map: live map no longer marks an untouched route as changed
  - 16dc74404 publish-activity: 再发一场 starts without the last event's lost answer
  - 33c170d6a publish-activity: after 重试 the form comes with its lists
- Proposal: OK
- Faults / questions: none verified.
  - Read: PublishMapScreen.loadRoute/routeToKeep/build/select/drag onEnded, liveMap (:143), TopicEditorScreen L18MapDraft binding (:219, mapSelection only written, form == baseline at :6710 is the dirty check); PublishActivityScreen 再发一场 (:1078-1082), apply(_:), applySubmit (answer .lost path at :2207), retry() (:2232-2252), loadOptions. With live data the map no longer writes mapPoint or selection back (drag that writes mapPoint is only on the non-live pin layer), so an untouched route stays unchanged; the review host keeps the old behaviour. 再发一场 resets answer to the init default .refused, so a later failed(nil) of the new event is no longer shown as the previous event's lost answer. 重试 now reads the three lists before applyAccess; retrying stays true during that read (button busy longer), no other change.
  - Compiles by reading: TopicEditorScreen.Chapter is Equatable, Chapter.route is not DEBUG-only, mapPoint is a settable CGPoint?, routeToKeep is internal static (testable import).
- Tests that must be green: L18ActivityGroupTests.theLiveMapLeavesTheEditorsRouteAsItWas (new), CheinUI/Tests/L18PublishTests/Contract.swift. Ran the 10 contract check files naming L18Publish (python, git archive of pr head and base): 70 passed on both. No contract check pins the removed lines (git grep at base and head empty). Swift tests not run.
- Lead should look at: CheinUI/Sources/L18Publish/PublishMapScreen.swift:99-109,366; CheinUI/Sources/L18Publish/PublishActivityScreen.swift:1078-1082,2243-2248
- Shared with other PRs: none (not in the overlap list)

## PR 1359
- Head: e8b8cfdcbd72797cebb6993f68a2ffff15e353fb  (branch pr/1359)
- Base: origin/ui/batch-1222-b32 at 915faa21f (no other open PR head contained)
- Size: 23 files, +1025 −228
- Files: App/CheinDataL15ChatsLive.swift, App/CheinDataL15SettingsLive.swift, App/CheinDataPrivacyYourDataLive.swift, App/LoginPasswordPage.swift, L15Account/{AboutScreen, AccountSupport, ConsentRecordScreen, DeregisterScreen, L15SettingsChats, L15SettingsData, LegalScreen, LoginPassword, MarketingScreen, MyDataCopyScreen, PrivacyScreen, PrivacyYourData, SettingsScreen, SignedInDevicesScreen, SupportRequestsScreen}.swift, CheinUI/Tests/L15AccountTests/PrivacyMediaTests.swift (new), Tests/AppUnitTests/PasswordSignInAppTests.swift, Tests/ContractChecks/test_dead_ends_account_1224.py, Tests/ContractChecks/test_settings_live_allin_1226.py (new)
- Commits:
  - e8b8cfdcb tests: the deletion time test moves to the account tests
  - 2789e73f0 privacy: an unread 附近的人位置分享 no longer fails the page and keeps 关闭
  - 56c5b0030 marketing: read only while the server cannot confirm a change
  - 04edabeb2 deregister: a lost answer is told in the WeChat form too
  - 99adf030b tests: 查询状态 over pages, 预计执行时间 in China time
  - bdff183be privacy: 漫游定位 stacks at the largest text
  - 50837debf settings: AI 对话记录 shows a day and an hour, not the server's raw time
  - a27940a69 support-requests: back from a request keeps the place in the list; no rows of the last account
  - 9c5f06fbb my-data-copy: 申请副本 stays after 仅可在申请时登录的设备上下载; no row into 暂不支持
  - 9e7e14b48 consent-record, signed-in-devices: a pull to refresh always ends
  - 794b2581f signed-in-devices: no rows of the last account, 退出失败 only when the device is still there
  - 9525e5167 consent-record: sign-in for a guest, 重试 when earlier records fail
  - 9b22d874b deregister: at the largest text the confirm bar ends the page
  - 65e6c7903 deregister: keep the form after the notice, look up a lost answer, no raw time
  - 78fb5bc72 settings: indent the guarded switches, second half
  - b03c8855c about, legal: no phone number missing while offline, no bundled text before the live one
  - c3a917344 marketing: a failed change no longer blocks every other switch
  - 3777b3f58 settings: indent the guarded switches
  - 1413df9db settings: own text per appeal, no dead switches for a guest, no marketing row without its reader
  - 0c5028045 account pages: 登录 opens on the app shell, not a second shell inside the page
  - bd5a10074 login-password: at the largest text 保存 follows the password field
  - bb00b439a login-password: 验证码已发送 only after the server sent it
  - c74954767 privacy: say only what the server holds; media, roam and switch faults with live data
- Proposal: QUESTION
- Faults / questions:
  1. [LIKELY] ask in private — CheinUI/Sources/L15Account/SupportRequestsScreen.swift
  2. [LIKELY] CheinUI/Sources/L15Account/PrivacyScreen.swift:955 — a read that ends after a write (writes changed, e.g. a roam withdrawal during 重试 of 定位设置加载失败) while livePrivacy is already set returns at once: the new values, the phase and the media list are all dropped, so the page keeps its error banner (or old media state) until the next tap. — Smallest repair: in that branch call loadLive() again instead of returning (the recursion is bounded by the same guard), or at least run loadLiveMedia.
- Checked, no fault: new protocol requirements (settingsAboutNow, settingsMarketingWritable, privacyMediaOffered, deregisterResumed) all have defaults in the public extension, live adapter implements them; L15SettingsPrivacy.roamCollecting has a default, so samples and fakes still build. Core is compiled into the app target, so the internal DeregistrationStatusRules.timestamp is reachable from App. ShezhiMarketingIndexPageModel.routeIsLive / resultPath, ComplianceMarketingConsent.value(_:), ComplianceStep.unknown, cancellationIntent(), MyDataCopyGate cases (switch exhaustive), cheinFrameOpen (CheinRoute, imported by L15Account) all exist. settleLocationWrite only reads (reconcileConsent = latest + journal resolve), no write. Marketing writes are off while the result route is not live (page read only, foot 暂不支持修改); receipts after a failed write only from the server's re-read list. presence-error was already a registered privacy state (Catalog.swift:18); no new host state. Copy short, no new colour beyond existing tokens, no CheinDesign or game file touched.
- Contract checks run on exported trees (base and head): every Tests/ContractChecks test that names L15Account or the changed App files (30 files at head) passes at head (309 passed); check_english_copy.py 0 problems at both.
- Tests that must be green: PrivacyMediaTests aRowOnALaterPageIsFoundThere, aFailedReadOrAMissingRowIsNoAnswer; PasswordSignInAppTests testASendErrorStandsUnderTheCodeField, testTheDeletionTimeIsWrittenInChinaTime; Tests/ContractChecks/test_settings_live_allin_1226.py, test_dead_ends_account_1224.py, test_privacy_row_lines_1225.py, test_no_ai_features_v1.py, test_wechat_delete_reconfirm.py, test_account_delete_proof_sets.py, test_password_sign_in_contract.py
- Lead should look at: CheinUI/Sources/L15Account/SupportRequestsScreen.swift (ask in private), CheinUI/Sources/L15Account/PrivacyScreen.swift:955, App/CheinDataL15SettingsLive.swift:369 (settleLocationWrite), App/CheinDataL15SettingsLive.swift:595 (deregisterLookup), App/CheinDataL15SettingsLive.swift:610 (deregisterResumed), CheinUI/Sources/L15Account/AccountSupport.swift:486 (login on the shell)
- Shared with other PRs: none

## PR 1371
- Head: 3f1a88c774afdbbe2a170541910a7db6af8e14b1  (branch pr/1371)
- Base: origin/ui/batch-1222-b32 at 915faa21f
- Size: 5 files, +28 −5
- Files: App/DeletedAccountLocalData.swift, App/MPGap/AccountPublish/TemplateScanARViews.swift, CheinUI/Sources/L18Publish/L18TpmCalendar.swift, CheinUI/Tests/L18PublishTests/L18MerchantDatesTests.swift, Tests/AppUnitTests/AppSessionPhoneLinkTests.swift
- Commits: 3f1a88c77 Upload consent is asked per member; the merchant apply calendar uses the Beijing day
- Proposal: OK
- Faults / questions:
  none. Read: the key literal "cy_scan_media_upload_consent" now has one home (DeletedAccountLocalData.scanUploadConsentKey), used by both the AppStorage and TemplateScanConsent.agreed; clearCaches (called from AppSession on sign-out / member change, and from remove) clears it on UserDefaults.standard, the same store the AppStorage uses. L18Publish already depends on CheinRoute; CheinZone.beijing is public. The test date 1798736400 is 2026-12-31 17:00 UTC = 2027-01-01 in Beijing. make(year:month:) still uses TimeZone.current, which only affects the weekday of day 1 of a calendar month and is zone-independent.
- Tests that must be green: L18MerchantDatesTests applyCalendarTodayIsTheBeijingDay; AppSessionPhoneLinkTests (fillMemberStores users); Tests/ContractChecks/test_no_ai_features_v1.py (reads the clearCaches body, still holds the NPCChatRecordsAsks line)
- Lead should look at: App/DeletedAccountLocalData.swift:23, CheinUI/Sources/L18Publish/L18TpmCalendar.swift:33
- Shared with other PRs: App/DeletedAccountLocalData.swift — 1331 and 1371, same function yes (both add lines to clearCaches right after the LeadGroupOutboxStore.clearAll line, and both add a static key above it: a textual conflict for whichever merges second; keep both)

## PR 1363
- Head: 79259dde8bb99c07e9a052458e3ec9a48939b05d  (branch pr/1363)
- Base: origin/ui/batch-1222-b32 at 915faa21f
- Size: 4 files, +42 −15
- Files: App/MPParityDeepLinkEntry.swift, App/NativeSessionLinkIntake.swift, Tests/AppUnitTests/GuestLinkGateTests.swift, Tests/AppUnitTests/MPParityDeepLinkRouteTests.swift
- Commits: 79259dde8 Links: the last club and publishing links open the native pages
- Proposal: QUESTION
- Faults / questions:
  1. [LIKELY] App/MPParityDeepLinkEntry.swift:418 — a link or tap to pages/publish/fabu/index with clubId (the app itself opens that page with query clubId, App/ClubOpsEventView.swift:203) now opens publish-topic and drops the club; before, the link kept the reviewed page that publishes into that club. Only scope keeps the reviewed screen. — Smallest repair: add "clubId" to reviewedOnly of the fabu row (or pass it as a param if publish-topic reads one).
- Checked, no fault: Row/Detail initialisers match (page, details, reviewedOnly; Detail param optional); clubDetailReviewedOnlyKeys had no other user; club detail with scan / scope now opens club-detail with id only (clubDetail drops other keys); templatedetail scope=my returns my-projects before the content path, so a member template number never opens a library template; no duplicate key in the rows literal; "my-projects", "publish-topic", "club-mine", "club-detail" are existing route ids. Guest: publish-topic is already the target of the topicadd and simple rows, so a guest gets the same native page as before for those.
- Tests that must be green: MPParityDeepLinkRouteTests testOldClubAndPublishingLinksOpenTheNativePages and the club owner link test (line ~620); GuestLinkGateTests testClubScanLinksOpenTheNativePage, the clubDetailUnsupportedKeys test (line 30)
- Lead should look at: App/MPParityDeepLinkEntry.swift:364, App/MPParityDeepLinkEntry.swift:418, App/MPParityDeepLinkEntry.swift:544, App/NativeSessionLinkIntake.swift:189
- Shared with other PRs: App/NativeSessionLinkIntake.swift — 1331, 1363, 1367: same function no (1331 adds NativeSessionLinkSheets and the onChange in the root view; 1363/1367 change request(_ link: MiniProgramPageLink) and clubDetailUnsupportedKeys); Tests/AppUnitTests/MPParityDeepLinkRouteTests.swift — 1331, 1363, 1367: same function no (1331 appends a test at the end; 1363 edits the club owner link test and adds one after it); App/MPParityDeepLinkEntry.swift and Tests/AppUnitTests/GuestLinkGateTests.swift — 1363, 1367 (1367 contains 1363)

## PR 1367
- Head: 7519809e05b8fbf09ef7c9254b66cf46b035c5b9  (branch pr/1367)
- Base: stacked on pr/1363 at 79259dde8 (which sits on origin/ui/batch-1222-b32 at 915faa21f); reviewed only the own commit
- Size: own commit 2 files, +26 −0 (whole PR against base: 4 files, +68 −15)
- Files: App/MPParityDeepLinkEntry.swift, Tests/AppUnitTests/MPParityDeepLinkRouteTests.swift
- Commits: 7519809e0 Links: an old club theme or template link opens the native page (contains 79259dde8 of 1363)
- Proposal: OK
- Faults / questions:
  none in the own commit. Read: new rows pages/club/topic-detail/index (topicId, then id, then clubId, else club-mine) and pages/publish/temp/index (template-editor; id → my-projects; scope reviewedOnly); scope=my on temp is stripped and the lookup runs again, so it ends in the row, not in a loop. No duplicate keys in the rows literal (85 rows, none twice). club-topic-detail takes only topicId in CheinAppRoot (line 192), so dropping clubId loses nothing; template-editor is an existing route id. The own commit changes the same function as 1363 (NotificationTapPage.page(path:query:content:), one early return added after 1363's templatedetail line) and the same rows table and the same test function (testOldClubAndPublishingLinksOpenTheNativePages); the fabu question in the 1363 block still applies to this PR.
- Tests that must be green: MPParityDeepLinkRouteTests testOldClubAndPublishingLinksOpenTheNativePages, plus the 1363 tests
- Lead should look at: App/MPParityDeepLinkEntry.swift:368, App/MPParityDeepLinkEntry.swift:428, App/MPParityDeepLinkEntry.swift:556
- Shared with other PRs: App/MPParityDeepLinkEntry.swift — 1363 and 1367, same function yes (stacked, 1367 adds to it); App/NativeSessionLinkIntake.swift — 1331, 1363, 1367 (own commit does not touch it; via 1363, same function no as 1331); Tests/AppUnitTests/MPParityDeepLinkRouteTests.swift — 1331, 1363, 1367: same function as 1363 yes, as 1331 no

## PR 1360
- Head: a58650774f46998c950bfb7ea86bc5531fd00a65  (branch ui/u2-1226-badge-unlock)
- Base: stacked on pr/1357 at 38d5f20a2 (which contains pr/1346); merge-base with origin/ui/batch-1222-b32 at 915faa21f. Reviewed only the two own commits (git diff pr/1357 pr/1360).
- Size: 7 files, +106 −13 (own commits)
- Files: App/CheinDataL08ClubsAdminLive.swift, CheinUI/Sources/L08Clubs/ClubRest.swift, CheinUI/Sources/L08Clubs/L08ClubsData.swift, Core/ClubBadgeManagementFlow.swift, Core/ClubBadgeManagementJournal.swift, Core/ClubBadgeManagementModels.swift, Tests/CoreTests/ClubBadgePageReadyTests.swift
- Commits:
  - 7f9806d14 Club badges: a request without an answer stops blocking after ten minutes
  - a58650774 Club badges: a closed, never applied request frees the next one
- Proposal: QUESTION
- Faults / questions:
  1. [CERTAIN] CheinUI/Sources/L08Clubs/ClubRest.swift:992 with App/CheinDataL08ClubsAdminLive.swift:376-379 — a refresh fails (detail or list read sets refreshError, so board.notice != nil and stale = true) while a request is still UNKNOWN or has just lapsed: the new "上次操作的结果未确认" note is hidden by `!stale`, and this PR removed the sentence from `notice`, so the page shows only "列表没刷新成功" and no longer says the last result is unconfirmed (pr/1357 did, inside the stale note). Smallest repair: drop `!stale` from the condition (show both notes), or keep appending the unconfirmed line to `notice` when unconfirmed.
  2. [CERTAIN] Core/ClubBadgeManagementFlow.swift:122-129 — coming back: a lapsed request sets `unconfirmed` for one refresh only; the next refresh resets it (line 83) and a LAPSED entry is never read again (`unresolved` filters UNKNOWN only), so after leaving and reopening the page nothing says the earlier create/grant was never confirmed, while create/grant are open again (a second create of the same badge is possible if the first did apply). The test pins this (ClubBadgePageReadyTests.testAnUnansweredRequestStopsBlockingAfterTenMinutes, second refresh asserts unconfirmed false). Lead decides whether one showing is enough. Smallest repair: keep `unconfirmed` true while the journal's last entry is LAPSED (until a new request is reserved).
  3. [LIKELY] Core/ClubBadgeManagementModels.swift:203, Core/ClubBadgeManagementFlow.swift:111 — the NOT_APPLIED receipt state appears nowhere else in the repo (no server doc), and pr/1357's own comment says the server has no read for an original badge request; this branch can only run against a server state that is not shown to exist. Smallest repair: confirm the server state name with the backend, or leave this commit out.
  4. [LIKELY] Core/ClubBadgeManagementJournal.swift:16-20 — the ten-minute lapse compares device wall-clock times (sentAt = Date(), now = Date.init); a device clock set forward frees the lock at once. Smallest repair: accept, or note it; no change needed if lead accepts.
  5. [CERTAIN] App/CheinDataL08ClubsAdminLive.swift:376-379 (carry-over from 1357) — refusal on the receipt read (ClubBadgeManagementFailure.forbidden or .server(msg) in flow.operationMessage): the board still drops the reason. 1360 KEEPS the 1357 loss: it removes even the fixed sentence from `notice` and replaces it with fixed copy in ClubRest.swift:993-997 that carries no reason. Smallest repair: pass flow.operationMessage (Chinese page only, via L08LiveMap.server) as the note detail when present.
- Tests that must be green: ClubBadgePageReadyTests (new testAnUnansweredRequestStopsBlockingAfterTenMinutes, testANotAppliedReceiptFreesTheNextRequest, testAnEntryWithoutATimeCountsAsOld, and existing), ClubBadgeGrantFlowTests, ClubBadgeOriginalConsumerRecoveryTests, ClubBadgeResultAttributionTests, ClubBadgeScreenStateTests, ClubBadgeSourceReceiptTests, K60ClubBadgeContractTests, CheinUI L08ClubsTests ClubMembersGroupTests. No Tests/ContractChecks file references the removed sentence or the new names (grepped at pr/1357 and pr/1360). No test covers the new ClubRest note (faults 1, 5).
- Lead should look at: CheinUI/Sources/L08Clubs/ClubRest.swift:992-1003, Core/ClubBadgeManagementFlow.swift:83, 106-129, Core/ClubBadgeManagementJournal.swift:12-22, 38, 51, App/CheinDataL08ClubsAdminLive.swift:374-379
- Shared with other PRs: App/CheinDataL08ClubsAdminLive.swift — 1352 (different function, ~line 85: no), 1357 (same function board(): yes), 1368 (same function board(): yes); CheinUI/Sources/L08Clubs/ClubRest.swift — 1346/1357 (1357 changed ClubBadgesPage.loadLive, this PR ClubBadgesPage.list: no), 1368 (contains this, no own change); L08ClubsData.swift, Core/ClubBadgeManagementFlow/Journal/Models.swift, Tests/CoreTests/ClubBadgePageReadyTests.swift — 1368 (contains this; no own change to them); ClubForms.swift, L08RsKit.swift, L08AdminBPages.swift, ClubMembersGroupTests.swift are listed for 1360 only through the contained 1346/1357 commits, not touched by own commits.
- Compile notes: L08LiveBadgeBoard init gains `unconfirmed: Bool = false` (default keeps other callers compiling); ClubBadgeManagementFlow init gains defaulted `now:`; entry `sentAtEpochMs` is optional so old journal files decode (tested). No issue found by reading.

## PR 1368
- Head: 460badce6860ee27e7195da2017fddcf68fe3524  (branch ui/u2-1226-badge-board)
- Base: stacked on pr/1360 at a58650774 (which contains pr/1357 and pr/1346); merge-base with origin/ui/batch-1222-b32 at 915faa21f. Reviewed only the own commit (git diff pr/1360 pr/1368).
- Size: 1 file, +1 −1 (own commit)
- Files: App/CheinDataL08ClubsAdminLive.swift
- Commits:
  - 460badce6 club-badges: a badge write still waiting for its answer shows as unconfirmed on the board
- Proposal: QUESTION
- Faults / questions:
  1. [CERTAIN] App/CheinDataL08ClubsAdminLive.swift:379 — no test covers the case the commit names. Within 1360 a full refresh already sets `unconfirmed` when anything is UNKNOWN (ClubBadgeManagementFlow.swift:129); the new `|| !flow.unresolved.isEmpty` changes the board only when refresh() returned early (guard !busy while a create/grant is in flight, or a ticket that went stale before line 129) and `unconfirmed` kept the previous refresh's value. That edge case is untested. Smallest repair: add one flow/board test where clubBadges runs while a write is busy and an UNKNOWN entry exists.
  2. [CERTAIN] App/CheinDataL08ClubsAdminLive.swift:376-379 (inherited from 1357/1360, not fixed) — a refusal on the receipt read (flow.operationMessage from .forbidden / .server(msg)) still never reaches the board: `notice` holds only refreshError and the unconfirmed note in ClubRest.swift:993-997 has fixed copy. 1368 KEEPS the 1357 loss. Also inherited, not fixed: ClubRest.swift:992 `!stale` hides the unconfirmed note whenever a refresh failed (see block 1360 item 1). Smallest repair: as in 1360 items 1 and 5.
- Tests that must be green: ClubBadgePageReadyTests, ClubBadgeScreenStateTests, ClubBadgeResultAttributionTests, ClubBadgeGrantFlowTests, K60ClubBadgeContractTests. No Tests/ContractChecks file references `unconfirmed: flow` or the board() body (grepped at pr/1368).
- Lead should look at: App/CheinDataL08ClubsAdminLive.swift:369-380, Core/ClubBadgeManagementFlow.swift:79-83, 129, CheinUI/Sources/L08Clubs/ClubRest.swift:992
- Shared with other PRs: App/CheinDataL08ClubsAdminLive.swift — 1357 and 1360 (same function board(): yes; this commit edits the line 1360 added), 1352 (different function: no). The other overlap files listed for 1368 (ClubForms, ClubRest, L08RsKit, L08AdminBPages, L08ClubsData, Core/ClubBadgeManagement*, ClubBadgePageReadyTests, ClubMembersGroupTests) come only through the contained 1346/1357/1360 commits; the own commit does not touch them.

## PR 1364
- Head: 4a90cc8adfd3bd2eb970b663dff10c6f57dc90c4  (branch ui/u2-1226-office-desk)
- Base: origin/ui/batch-1222-b32 at 915faa21f (not stacked)
- Size: 5 files, +117 −9
- Files: CheinUI/Sources/L09ClubOffice/CheckinScreen.swift, CheinUI/Sources/L09ClubOffice/CustomersScreen.swift, CheinUI/Sources/L09ClubOffice/L09CustomersLive.swift, CheinUI/Sources/L09ClubOffice/LiveBoardScreen.swift, CheinUI/Tests/L09ClubOfficeTests/OfficeDeskTests.swift (new)
- Commits:
  - d289b9a1f club-live-board: the 15 s refresh also starts for a board that arrives after a failed or empty first read
  - 51b0a16cb club-checkin: a record without its theme no longer shows a theme row that opens nothing
  - bcc0f6e98 club-customers: a pull's answer never replaces the rows of a filter or search chosen while it was on its way
  - 4a90cc8ad club-customers: a note saved on a customer shows on the list row on return; office desk tests
- Proposal: QUESTION
- Faults / questions:
  1. [CERTAIN] CheinUI/Sources/L09ClubOffice/CustomersScreen.swift:497 — coming back after a second customer: save a note on customer A, go back (row A shows 备注), open customer B, go back: row A has lost the 备注 dot. office.customerRemark keeps one slot only, and OfficeChrome.swift:106 (unchanged) clears it when another customer detail opens; the list rows are not read again on return (.task(id: liveKey) does not rerun). Smallest repair: on a confirmed save also patch the matching row in liveRows (or keep saved remarks per member id).
  2. [CERTAIN] CheinUI/Tests/L09ClubOfficeTests/OfficeDeskTests.swift — none of the three UI repairs is covered: the new poll `.task(id: board?.running == true)` (LiveBoardScreen.swift:95-102), the disabled theme row without topicID (CheckinScreen.swift:543-559) and the pull guard `asked == shownRowsKey` (CustomersScreen.swift:387-389) have no test; the remark test only checks `saved ?? row.remark`. The other tests pin existing behaviour. Smallest repair: none required if lead accepts; otherwise lift the pull guard key into a testable helper.
- Checked, no fault found: LiveBoardScreen poll starts once after the first loaded running board, stops when it ends (id flips), sample mode guarded by `live != nil`, no double read at start; failed reads keep the board and say 刷新失败，请重试 as before. CheckinScreen: action already did nothing without topicID, now no chevron, disabled, no link trait; ternaries `[] : .isLink` and `Text("")` type-check by reading. CustomersScreen pull: a dropped answer leaves the filter task's own read to land; remark saved only after `.saved` server answer (CustomerDetailScreen.swift:641-643). Test names and init labels match sources (L09LiveCustomer, L09CheckinRecord, L09CheckinLiveMap.state, L09RefreshKeep.keepsPage, L09CustomerDetailLive.state, L09Params.int, L09ClubResolve.state). No colour, copy, CheinDesign or host-state change.
- Tests that must be green: CheinUI L09ClubOfficeTests OfficeDeskTests (new, 9 tests) and the existing L09ClubOfficeTests. No Tests/ContractChecks file references the changed lines (no removed string).
- Lead should look at: CheinUI/Sources/L09ClubOffice/CustomersScreen.swift:385-389, 496-521, CheinUI/Sources/L09ClubOffice/OfficeChrome.swift:104-120, CheinUI/Sources/L09ClubOffice/LiveBoardScreen.swift:89-103
- Shared with other PRs: none (no file of this PR in overlap2.txt)

## PR 1386
- Head: e63f4afe058eedd51c0f91482776712d2689e7fb  (branch ui/u3-allin4-blankpages-1226)
- Base: origin/ui/batch-1222-b32 at 915faa21f (not stacked)
- Size: 3 files, +110 −13
- Files: App/DesignSystem/CYSquareRouteMapCard.swift, App/TopicTeamsCard.swift, Tests/ContractChecks/test_u3_allin4_blankpages_1226.py (new)
- Commits:
  - 6d49ccd0e Topic teams card: let its first read run (QA-1226 F21)
  - 2d03e768f Post route map: let its first read run (QA-1226 F32)
  - e63f4afe0 Contract checks for the blank-page repairs F21 and F32
- Proposal: QUESTION
- Faults / questions:
  1. [CERTAIN] App/DesignSystem/CYSquareRouteMapCard.swift:29-41 — F32 changes nothing a player sees: no code in App or CheinUI creates SquareRouteMapProvider or sets `\.squareRouteMap` (git grep at pr/1386: the type exists, nothing instantiates it), so `provider` is always nil, and load() now runs only to set `.empty`; the one call site (App/SquareDetailView.swift:375) passes no snapshotURL, so the card stays empty as before. The repair is right by reading, but the "route map never loaded" finding has a second cause it does not touch. Smallest repair: none in this PR; lead to decide whether F32 counts as fixed.
  2. [CERTAIN] App/TopicTeamsCard.swift:51-55 — while the first read runs, the zero-height line sits in the topic page's LazyVStack (TopicDetailView.swift:550, spacing CYDS.Space.x4) with `.padding(.horizontal)`, so one extra x4 gap shows and then closes when no team comes back (layout jump on every topic without teams). Smallest repair: accept; or run the read from a view that is always drawn on the page (task on the caller) instead of a placeholder inside the stack.
  3. [LIKELY] App/TopicTeamsCard.swift:130-144 — the nearby-teams read (topic's first stop coordinates, not the player's) now actually runs in Release where it never ran before; the shown card lists other players' teams. It is the existing RTEAMS-1 design, not new code, but it is a behaviour that reaches Release for the first time. Lead to confirm it is meant to be live.
- Checked, no fault found: every end of TopicTeamsCard.load() (no source, no stop coordinates, an answer or a failed read) sets readTopic, a cancelled or other-topic read changes nothing, a failed read still shows no card; a topic change makes `waiting` true again so the task reruns. CYSquareRouteMapCard `.idle` with a snapshot keeps the old snapshot card, `.empty` unchanged. No CheinDesign folder, colour, copy or game file touched (App/DesignSystem is not CheinDesign). Contract check strings match the sources (three `readTopic = captured`, the `if let result` block, `case .idle:`..`case .empty:` slice, load strings). No earlier contract check references the changed lines (grepped Tests at base).
- Tests that must be green: Tests/ContractChecks/test_u3_allin4_blankpages_1226.py (TopicTeamsCardFirstRead, SquareRouteMapFirstRead). No Swift test covers either repair.
- Lead should look at: App/TopicTeamsCard.swift:38-58, 128-144, App/DesignSystem/CYSquareRouteMapCard.swift:21-57, App/SquareDetailView.swift:375, App/SquareRouteMapProvider.swift
- Shared with other PRs: none (no file of this PR in overlap2.txt)

## PR 1361
- Head: 71190c22ed0db0a1afae8ef906bc535a693379da  (branch pr/1361)
- Base: origin/ui/batch-1222-b32 at 915faa21f
- Size: 10 files, +530 −86
- Files: App/CheinDataL17TopicsLive.swift, L17Topics/L17TopicsData.swift, L17Topics/Templates.swift, L17Topics/TemplatesFidKit.swift, L17Topics/TemplatesFidPreview.swift, L17Topics/Topics.swift, CheinUI/Tests/L17TopicsTests/Contract.swift, Tests/AppUnitTests/L18TemplateSaveTests.swift, Tests/ContractChecks/test_u3_allin2_themesheets_1226.py, Tests/ContractChecks/test_u3_allin_themes_1226.py
- Commits:
  - 64d9959b2 themes: template shelf keeps games only the server lists
  - 2bef40e5a themes: a refused template or theme opens its dead-link state, not a retry
  - 44384a00b themesheets: topic report keeps the server sentence on the Chinese page only, no 暂时还不能举报 line
  - 98fc6f151 themesheets: 用这个模板 copies the theme on the server and opens that draft
  - 71190c22e themesheets: 开局前准备 scrolls at the largest text, so 开始游玩 stays reachable
- Proposal: FAULT
- Faults / questions:
  1. [CERTAIN] CheinUI/Sources/L17Topics/TemplatesFidKit.swift:899 (used at Templates.swift:1258 and TemplatesFidPreview.swift:139) — the editor does not open on the draft. After the server makes the copy, the page pushes `publish-topic` with `["topicId": id]`. In the live app that push goes L17 Catalog → CheinRoutedPage (publish-topic is in nativeWhenLive) → CheinRoute.resolver → `L18RootParams.filter`, and CheinAppRoot.swift:245 lets only `name`/`color`/`desc` through for publish-topic. `topicId` is dropped, so the player gets an empty new-route form while a draft copy now sits on the server. The commit's "opens that draft" fails in every live case. No test covers the cross-lane hand-off: the Contract test checks only the `step` mapping. — Smallest repair: add `"topicId"` to the publish-topic keys in `L18RootParams.filter` (CheinAppRoot.swift:245), or push `project-edit` with `topicId`, whose keys already include it. Add a test that pins it.
  2. [LIKELY] App/CheinDataL17TopicsLive.swift:413 — `themeUses` keeps a `.copied` model per account and theme for the whole app life. If the player deletes that draft later, every later 用这个模板 tap reopens the deleted id and never makes a new copy. The Core model works this way by design (mini k9). Noted only as a coming-back case. — Smallest repair: none required now; clear the entry when the draft's open read fails.
- Tests that must be green: CheinUI L17TopicsTests Contract.swift (shelfKeepsGamesOnlyTheServerLists, topicReportSaysWhatTheServerAnswered, themeUseOpensTheServersDraft); AppUnitTests L17ThemeUseTests (3 tests); Tests/ContractChecks/test_u3_allin2_themesheets_1226.py, test_u3_allin_themes_1226.py. I ran these two Python files plus the 21 base checks that read the changed L17 files: all green except 2 test_template_authoring_contracts failures that are red on base too.
- Lead should look at: CheinUI/Sources/CheinApp/CheinAppRoot.swift:245, CheinUI/Sources/L17Topics/TemplatesFidKit.swift:899, CheinUI/Sources/L17Topics/Templates.swift:1245-1264, CheinUI/Sources/L17Topics/TemplatesFidPreview.swift:125-145, App/CheinDataL17TopicsLive.swift:411-438
- Shared with other PRs: none (not in overlap2.txt)

## PR 1362
- Head: 9a8d96917805d1783e32a3d82327ab07863b19c0  (branch pr/1362)
- Base: origin/ui/batch-1222-b32 at 915faa21f
- Size: 5 files, +272 −81
- Files: App/FreeExplorationViews.swift, App/FreeExploreReceiptResolveScreen.swift, App/MPGap/PlayRoam/FreeExplorationEndingLetter.swift, App/NativeR2/FreeExplore/NativeFreeExploreBundleDetailView.swift, Tests/ContractChecks/test_free_explore_pages_1226.py
- Commits:
  - b26724b20 Free exploration pages: retry and offline states, weak location, largest text, shared haptics
  - 9a8d96917 fix(free explore): shop names below the photo follow light and dark
- Proposal: FAULT
- Faults / questions:
  1. [CERTAIN] App/FreeExplorationViews.swift:2254-2261 (`FreeExploreServerReason.text`, used at :2135, :2292, FreeExploreReceiptResolveScreen.swift and NativeFreeExploreBundleDetailView.swift) — on an English page, any server message with a space and no Han characters is shown verbatim. This breaks the rule that a server sentence appears only on the Chinese page. That branch also skips the `PlayerSafeMessage` leak filter, so a raw English error text with spaces, for example an exception line, reaches the player. — Smallest repair: on a non-Chinese locale, return nil so the caller shows its own localized line, i.e. `guard LocaleDisplay.isChinese(locale) else { return nil }`.
  2. [LIKELY] App/FreeExplorationViews.swift:1331-1343, :1538 — `PlayExperienceCoordinator.load()` clears `snapshot` before it reads, and keeps the last good read only when the device is offline. So a pull or 刷新 that fails with a server error (5xx, refusal) replaces the run, or an open store page, with 加载失败，请重试 (`playx.error.mp`) plus 重新加载. The rule is that a failed pull keeps the page and says 刷新失败，请重试. The clearing itself predates this PR; the new failure page makes it visible. — Smallest repair: on reload, keep the last snapshot for every failure, not only offline, and show 刷新失败，请重试 over it. If that is out of scope, ask the lead.
  3. [CERTAIN] Tests/ContractChecks/test_free_explore_pages_1226.py — the checks are source-string checks only. No test covers the English-locale branch of `FreeExploreServerReason`, which is why fault 1 is not caught.
- Tests that must be green: Tests/ContractChecks/test_free_explore_pages_1226.py (10 passed), test_category_roam_registration.py (5 passed), test_play_experience_contracts.py (16 passed, 5 skipped), test_play_gameplay_mode_separation.py (17 passed), test_localization_key_catalog_contract.py (6 passed). test_community_media_integration.py has 2 failures on base, so its result is not new. No Swift test covers these views.
- Lead should look at: App/FreeExplorationViews.swift:2254-2261, :1329-1352, :1371 (去报名 → dismiss, same as PlayEmptyStateCard), :1538, :1631 (重新加载 on 这家门店暂不可用 also shows when the store is just missing from a good read), App/FreeExploreReceiptResolveScreen.swift:68, App/NativeR2/FreeExplore/NativeFreeExploreBundleDetailView.swift:53,94
- Shared with other PRs: none (not in overlap2.txt)

## PR 1369
- Head: 7d61bd602e8c61996c93b3881b0b78fe9c32bf9a  (branch pr/1369)
- Base: stacked on pr/1356 at 1987e5a8c (1356 head; merge-base with origin/ui/batch-1222-b32 is 915faa21f). Only the commit of 1369 on top of 1356 was reviewed.
- Size: own commit 1 file, +1 −1 (full stack against base: 5 files, +233 −29, same as 1356)
- Files: CheinUI/Sources/L18Publish/TopicEditorScreen.swift
- Commits:
  - 7d61bd602 Theme editor: the date-ok note stands above its own function again
- Proposal: QUESTION
- Faults / questions:
  1. [CERTAIN] CheinUI/Sources/L18Publish/TopicEditorScreen.swift:6490-6494 — fixed. The `date-ok` doc comment now stands above `confirmWheelDate()`. `wheelToday` keeps only its own comment. No code changed.
  2. [CERTAIN] Tests/AppUnitTests/L18TopicSendLiveTests.swift, CheinUI/Tests/L18PublishTests — not fixed. The missing tests found in 1356 are still missing in 1369. Nothing covers `L18TopicPass.today(now:)` (China-time today), `L18TopicPass.day(_:_:_:plus:)`, the month arrow going forward from an old date, `L18TopicWire.clipped(_:utf16:)`, or the UTF-16 limits in `forkComplete`. The existing `topicForkNeedsAQuestionAndTwoOrThreeFilledOptions` uses ASCII only, so a count change cannot turn it red. — Smallest repair: add Swift Testing cases in L18PublishTests: today at 23:30 UTC equals the next China day; an emoji question of 101 emoji fails forkComplete; clipped never cuts an emoji; day(2026,12,31, plus: 1) == (2027,1,1).
- Tests that must be green: CheinUI L18PublishTests (L18TopicContentTests topicForkNeedsAQuestionAndTwoOrThreeFilledOptions); AppUnitTests L18TopicSendLiveTests (aValueSetBackAfterASaveWithALostAnswerIsSentAgain, aLostAnswerTwiceStillComparesWithTheServer, theReferenceIsTheStoredCopyOnlyWhileAnOutcomeIsUnknown, anUpdateWithoutAnAnswerMarksTheTopicAndSettlingKeepsTheMark, anEditorWithAKnownOutcomeLeavesNoMark). I ran the 8 ContractChecks files that read the L18 files: 55 passed on base, 1356 and 1369 alike.
- Lead should look at: CheinUI/Sources/L18Publish/TopicEditorScreen.swift:6487-6494
- Shared with other PRs: TopicEditorScreen.swift, L18TopicPass.swift, L18TopicStoryWire.swift, App/CheinDataL18TopicSendLive.swift, Tests/AppUnitTests/L18TopicSendLiveTests.swift — 1356 and 1369 (1369 contains 1356). The own commit changes only a comment, next to `wheelToday` and `confirmWheelDate`, which 1356 added or changed. No function body changes. If 1369 merges, 1356 is redundant.

## PR 1366
- Head: 3ac670579e563d84b89c421a6705c78488f4fdd9  (branch pr/1366, area signupsheet)
- Base: origin/ui/batch-1222-b32 at 915faa21f. Stacked: it contains pr/1314 (eb4a20100, which contains pr/1309 8323675b8) and pr/1325 (b4ae9e650 = ui/u3-allin-signup-1226), joined by the clean merge 357f000f3 (remerge-diff is empty). Only the own commits were reviewed: diff 357f000f3..pr/1366. The own commits change no function in the code that 1325 changed. They only read 1325's flow.waitlistRefusal and catch its ActivityHostCancelFailure.busy.
- Size: own 7 files, +165 −8 (whole PR against base: 18 files, +577 −39)
- Files: App/ActivityHostCancelView.swift, App/CheinDataL11CheckoutLive.swift, App/RegistrationSheetView.swift, CheinUI/Sources/L11Checkout/L11LiveHostCancel.swift, Tests/AppUnitTests/PremergeScreensViewModelTests.swift, Tests/AppUnitTests/QA201LiveEventDetailTests.swift, Tests/ContractChecks/test_u3_allin2_signupsheet_1226.py (new)
- Commits:
  - 420313d4b fix(signupsheet): show the kept waitlist refusal above the state
  - 42ca1f998 fix(signupsheet): say that an earlier host cancel is still running
  - 35edfe394 fix(signupsheet): official status note follows the sentence rule
  - 3ac670579 test(signupsheet): contract and Swift tests for the three repairs
- Proposal: QUESTION
- Faults / questions:
  1. [CERTAIN] App/RegistrationSheetView.swift:857-860 (with Core/RegistrationUIFlow.swift:582/595 from 1325). Case: the server refuses a waitlist join or cancel and its msg is empty, English, a code, contains "error" or "exception", or is longer than 80 characters. waitlistRefusalSentence then keeps nil, so waitlistRefusalLine returns nil and the section draws no line on either page. On the English page our own line "The waitlist didn’t accept this…" appears only when the server sent a usable Chinese sentence. So the refusal loses its reason, and only the re-read state shows. The doc comment at RegistrationUIFlow.swift:593-594 and the test comment at RegistrationWaitlistFlowTests.swift:174 both say "the page then says its own line", but it never does. Smallest repair: keep a refusal flag (or scope) in the flow apart from the sentence. Show the Chinese sentence when it is usable, otherwise our own line, on both pages, whenever there was a refusal.
  2. [CERTAIN] App/RegistrationSheetView.swift:852-858. The new waitlistRefusalLine and its doc comment were put between serverLine's doc comment and serverLine, so serverLine's comment now sits on the wrong function. Smallest repair: move the comment. PR 1376 commit cd1838513 does exactly that.
- Tests that must be green: PremergeScreensViewModelTests.testActivityHostCancelModelSaysBusyAndFiltersTheRefusal; QA201LiveEventDetailTests.testWaitlistRefusalLineIsChineseOnlyAndEnglishHasItsOwn, testOfficialStatusNoteFollowsTheSentenceRule; Tests/ContractChecks/test_u3_allin2_signupsheet_1226.py (all pass when run on an exported head tree); test_host_cancel_ack.py (its completionNotice substring is still present); test_u3_allin_events_1226.py; test_u3_allin_signup_1226.py; test_u3_qa508_1225.py. ContractChecks run on the exported head tree: no new failures against the stacked base 357f000f3 (the same 679 FAIL/ERROR lines, all from folders the export leaves out).
- Notes (checked, no fault): L11LiveHostCancelResult.busy is handled in its only switch (L11LiveHostCancel.swift:157); the only other switch over the result is CheinDataL11CheckoutLive, and the default conformer returns .refused. The new import L11Checkout in ActivityHostCancelView brings no name clash (only L11ServerSentence is used). The busy line is shown without a re-read. The paused/blocked note only changes text; the action row still says 活动已暂停 / 暂不可报名. Copy is short, there is no new colour, and the English page shows no Chinese server text.
- Lead should look at: App/RegistrationSheetView.swift:852-860, 1512-1518; Core/RegistrationUIFlow.swift:578-600; App/ActivityHostCancelView.swift:68-81, 148-151; App/CheinDataL11CheckoutLive.swift:105-106, 336-347
- Shared with other PRs (all with 1376; git merge-tree --write-tree pr/1366 pr/1376 is clean, tree 521bba98c):
  - App/ActivityHostCancelView.swift: 1366 and 1376, the same functions (submit, serverSentence, blocked/cancelled sections), changed by the same commit 42ca1f998, which both contain. 1376 has no own change here. No conflict.
  - App/CheinDataL11CheckoutLive.swift: 1366 and 1376 share cancelHostedActivity (.busy, commit 42ca1f998). official()/officialNotice is changed by 1366 only (35edfe394). No conflict.
  - App/RegistrationSheetView.swift: 1366 and 1376 share waitlistRefusalLine and waitlistSection (420313d4b). 1376 then changes the same waitlistSection line again (shownWaitlistRefusal) and moves the doc comment; 1366 has nothing beyond the shared commit. No conflict.
  - CheinUI/Sources/L11Checkout/L11LiveHostCancel.swift: 1366 and 1376, the same enum case and send() (shared 42ca1f998). No conflict.
  - CheinUI/Sources/L11Checkout/Chrome.swift, L11CheckoutData.swift, L11LiveDetail.swift, CheinUI/Tests/L11CheckoutTests/LiveDetail.swift, Core/ActivityHostCancel.swift, Core/RegistrationUIFlow.swift, Tests/CoreTests/ActivityHostCancelTests.swift, RegistrationWaitlistFlowTests.swift, test_u3_allin_events_1226.py, test_u3_allin_signup_1226.py, test_u3_qa508_1225.py: overlap only through the stacked 1309/1314/1325 commits. No own change by 1366. 1376 changes RegistrationUIFlow.swift and RegistrationWaitlistFlowTests.swift itself, and 1366 does not.
  - Tests/AppUnitTests/QA201LiveEventDetailTests.swift: own change by 1366 only (1376 has it only through 1314). No conflict.
  - Tests/AppUnitTests/PremergeScreensViewModelTests.swift: 1366 with 1335, 1373, 1389 (not reviewed here). 1366 appends one test at the end of the class.

## PR 1376
- Head: c2586aed4d8a3423d8065fce06e6505b03b47327  (branch pr/1376, area signuplock)
- Base: origin/ui/batch-1222-b32 at 915faa21f. Stacked: it contains pr/1314 (eb4a20100, which contains pr/1309) and pr/1325 (b4ae9e650 = ui/u3-allin-signup-1226), joined by the clean merge 357f000f3. It also contains the first two commits of PR 1366 (420313d4b, 42ca1f998) but not the 1366 head. It does not contain pr/1366, and 1366 does not contain 1376. Own commits reviewed: 6c5f3c750..c2586aed4, diff 42ca1f998..pr/1376. The two shared 1366 commits are covered in block 1366. The own commits change functions that 1325 changed: RegistrationUIFlow.mutateWaitlist (one added line, waitlistRefusalScope = scope) and the waitlistSection drawing that 1366/420313d4b added.
- Size: own 12 files, +944 −41 (from 357f000f3 with the two 1366 commits: 15 files, +975 −41; whole PR against base: 25 files, +1387 −72)
- Files: App/RegistrationSheetView.swift, Core/RegistrationContracts.swift, Core/RegistrationCoordinator.swift, Core/RegistrationProduction.swift, Core/RegistrationService.swift, Core/RegistrationUIFlow.swift, Tests/ContractChecks/test_u3_allin4_signuplock_1226.py (new), Tests/CoreTests/RegistrationCoordinatorTests.swift, RegistrationProductionTests.swift, RegistrationServiceTests.swift, RegistrationUIFlowTests.swift, RegistrationWaitlistFlowTests.swift
- Commits:
  - 6c5f3c750 fix(signuplock): free a refused sign-up only on the server's proof, per event
  - 0d954554c fix(signuplock): the durable create journal follows the same proof
  - 636963015 fix(signuplock): show the refusal sentence and the re-check on the sheet
  - afdc6a5ec fix(signuplock): a 409 with a machine code is no price change; journal clears only after the read
  - eaa82defa test(signuplock): refused sign-up cases, per-event lock and restart
  - e3719a17b fix(signuplock): ui-3 corrections: saved-unconfirmed order, read first, faults stay unknown
  - cd1838513 fix(signuplock): conflict line through serverLine, waitlist line per ticket, comment order
  - c2586aed4 test(signuplock): saved-unconfirmed, server faults, read-first, waitlist ticket scope
- Proposal: FAULT
- Faults / questions:
  1. [CERTAIN] App/RegistrationSheetView.swift:1291 and :2290. Case: English page, the create answers 409 and the price or offer changed. createConflictMessage is our own copy (CheckoutOrderRebuildRule, W8Text.t), so in English it is "The price was updated. Please confirm again". serverLine then drops it, because L11ServerSentence.usable needs Chinese characters. The dock line loses its subtitle, and the arrow.clockwise section in RegistrationOperationSections is not drawn at all. The English page no longer says why it has to be confirmed again. Unit tests miss this because W8Text.isChinese is forced true under XCTest. test_u3_allin4_signuplock_1226.py Corrections1226.test_conflict_line_uses_server_line pins the faulty form. Smallest repair: show createConflictMessage as it is (it is app copy, not a server sentence), and change that contract check to match.
  2. [CERTAIN path; LIKELY in practice] Core/RegistrationProduction.swift:196-197 (consent read and waitlist offer check, before the journal write at :203-204) and :258; Core/RegistrationCoordinator.swift:386-393, 426-428; App/RegistrationSheetView.swift:2305-2312. Case: with the production service, the consent read (latestConsent, which decodes RegistrationResponse) or the offer read is refused with a body code other than 200 during create. That throws RegistrationResponseFailure before any create is sent. The coordinator treats it as a create refusal and runs the own-order read. RegistrationProductionService.ownRegistrationID finds no journal record and throws invalidRequest, so the sign-up becomes outcomeUnknown ("可能已报名，请先核对订单"). It offers 核对订单, which can never succeed because each recheck throws the same way, and the old RegistrationUncertainOrdersCheck is no longer shown. A refusal is shown as an unknown result, and the button is dead. Smallest repair: in production create, rethrow a refusal from before the journal write as proven "no order" (or a distinct error) so the coordinator frees the sign-up without the read.
  3. [CERTAIN] Core/RegistrationCoordinator.swift:425-428 and App/RegistrationSheetView.swift:2305-2312. Case: the re-check itself fails (network, malformed list, a grant without api/registration/list). recheckRefusedCreate returns .applied and changes nothing, so the page just shows the same button again with no 刷新失败，请重试 or registration.w206.checkOrdersFailed line. The replaced RegistrationUncertainOrdersCheck did show its failed line. Smallest repair: keep a recheck-failed flag in the coordinator or flow and draw the failed line under the button.
  4. [LIKELY, QUESTION] App/RegistrationSheetView.swift:1300. Case: a refusal that leads to the player's own order (PENDING_ORDER_EXISTS, ORDER_SUPERSEDED, REGISTRATION_SAVED_UNCONFIRMED, or found by the read). creationState is .responseReceived and the order section shows the order, but the dock draws RegistrationSubmitFailure(quoteRefusal: true), titled 暂不可报名 with the server line, and may offer 重新获取价格 (quoteRetryAction). That says the opposite of the order shown under it. Smallest repair: in the .responseReceived case show no failure line, or a non-refusal line.
  5. [CERTAIN, carried from 1366 fault 1] App/RegistrationSheetView.swift:854-857 (now fed by shownWaitlistRefusal). A waitlist refusal without a usable Chinese sentence still draws nothing on either page.
- Tests that must be green: RegistrationCoordinatorTests (testRefusalDecodesErrorCodeAndExistingOrder, testNoOrderErrorCodeFreesAfterTheOwnOrderReadAndKeepsSentence, testExistingOrderRefusalLeadsToThatOrder, testRefusalWithoutCodeReadsOwnOrdersAndNoneFrees, testRefusalAfterOrderWrittenLeadsToTheFoundOrder, testFailedReceiptReadStaysUnknownUntilRecheck, testSavedUnconfirmedOpensTheSavedOrder, testServerFaultsStayUnknownWithoutRead, testNoAnswerStaysUnknownWithoutReceiptRead, testUnknownSignupBlocksOnlyItsOwnEvent); RegistrationProductionTests (testRefusedCreateWith…AfterRestart ×3, testNoOrderErrorCodeClearsTheJournalOnlyOnceTheOwnOrderReadAgrees, testSavedUnconfirmedBecomesTheReceiptAcrossRestart, testExistingOrderErrorCodeBecomesTheReceipt, testGrantWithoutReceiptPathKeepsTheLockAndReadsNothing); RegistrationServiceTests (testRefusedConsentKeepsCodeAndSentence, testOwnRegistrationRead… ×3); RegistrationUIFlowTests (testUnknownSignupOfOneEventLeavesAnotherEventOpen, testRefusedSignupKeepsTheServerSentence); RegistrationWaitlistFlowTests.testWaitlistRefusalBelongsToItsTicket; Tests/ContractChecks/test_u3_allin4_signuplock_1226.py (new; passes on an exported head tree), test_u3_allin2_signupsheet_1226.py, test_u3_allin_signup_1226.py. ContractChecks run on the exported head tree: no new failures against the stacked base 357f000f3 (the same 679 FAIL/ERROR lines, all from folders the export leaves out). None of these tests covers faults 1-4.
- Notes (checked, no fault): the new protocol requirement ownRegistrationID has a default implementation (it throws notConfigured), so UnconfiguredRegistrationBackend and RegistrationFixtureStore still conform, and RegistrationProductionService and RegistrationService implement it. RegistrationResponseFailure keeps its init(code:message:) shape with defaulted new labels. The creationState switches are exhaustive. The strings registration.w206.checkOrders and registration.form.readingStatus exist in Localizable.xcstrings. The receipt read asks only for the signed-in account's own orders and checks memberId. owner_type 3 matches the existing order list form. No new colour, sound or copy beyond the server-line rule. No CheinDesign or game file is touched.
- Lead should look at: App/RegistrationSheetView.swift:1287-1306, 2288-2315; Core/RegistrationCoordinator.swift:342-405, 407-442, 495-511; Core/RegistrationProduction.swift:189-232, 246-270; Core/RegistrationService.swift:95-162; Core/RegistrationUIFlow.swift:158-175, 224-225, 411-421
- Shared with other PRs (all with 1366; git merge-tree --write-tree pr/1366 pr/1376 is clean, tree 521bba98c):
  - App/ActivityHostCancelView.swift: 1366 and 1376, the same functions, through the shared commit 42ca1f998 only. No own change in 1376. No conflict.
  - App/CheinDataL11CheckoutLive.swift: 1366 and 1376 share cancelHostedActivity (42ca1f998). 1376 does not change official()/officialNotice, which 1366's 35edfe394 changes. No conflict.
  - App/RegistrationSheetView.swift: 1366 and 1376. The same function is changed: waitlistSection (1376 swaps flow.waitlistRefusal for flow.shownWaitlistRefusal on the line 420313d4b added) and the doc comments above waitlistRefusalLine/serverLine. 1376 also changes submitPhase, submitFailure and RegistrationOperationSections, which 1366 does not. No conflict, because 1366 has nothing there beyond the shared commit.
  - CheinUI/Sources/L11Checkout/L11LiveHostCancel.swift: 1366 and 1376, the same enum and send(), through the shared commit only. No conflict.
  - Core/RegistrationUIFlow.swift: own change by 1376 only (createRefusal, recheckRefusedCreate, focus in open, confirm tail, shownWaitlistRefusal, scope in mutateWaitlist). 1366 has it only through 1325. No conflict.
  - Tests/CoreTests/RegistrationWaitlistFlowTests.swift: own change by 1376 only (adds one test). 1366 has it through 1325. No conflict.
  - CheinUI/Sources/L11Checkout/Chrome.swift, L11CheckoutData.swift, L11LiveDetail.swift, CheinUI/Tests/L11CheckoutTests/LiveDetail.swift, Core/ActivityHostCancel.swift, Tests/CoreTests/ActivityHostCancelTests.swift, Tests/AppUnitTests/QA201LiveEventDetailTests.swift, test_u3_allin_events_1226.py, test_u3_allin_signup_1226.py, test_u3_qa508_1225.py: both PRs carry these only through the stacked 1309/1314/1325 commits (QA201 is also changed by 1366's own 3ac670579). No own change by 1376.

## PR 1370
- Head: 29ec5389413e5a30dee6f13b8d0064c64f3c1326  (branch ui/games-fix-kits-1226)
- Base: stacked on pr/1349 at 05569d7f3 (pr/1349 head; pr/1349 merge-base with origin/ui/batch-1222-b32 at 915faa21f). Only the 3 own commits are reviewed.
- Size: 9 files, +184 −94 (own commits)
- Files: App/NativeR2/Games/NativeGameAnswerKits.swift, NativeGameBarterMixerKits.swift, NativeGameKitsB.swift, NativeGameKitsC.swift, NativeGameScreenHost.swift, NativeGameSortKits.swift, Resources/Localizable.xcstrings, Tests/AppUnitTests/NativeGameSparseTaskTests.swift, Tests/ContractChecks/test_games_kits_a_1224.py
- Commits:
  - 36909a07d Games: mixer, scratch card, slow task, estimate and hidden object always have a way on
  - d41a4a2cb Tests: expected failures of the sparse tasks become plain tests; reload tests
  - 29ec53894 fix(games): the countdown starts on the first tap (countdown added to directWriteKinds)
- Proposal: QUESTION
- Faults / questions:
  1. [LIKELY] App/NativeR2/Games/NativeGameSortKits.swift:652 and :681 — slow task with started=true and no daysLeft from the server (or a negative one): the page now shows waitHint and a disabled 明天再来, with no reload on the page. The commit says every one of these kits "always has a way on"; estimate, hidden object and mixer got a mp.common.reload button for their missing data, the slow task did not. Honest (the contract at Core/PlayKitScreenContracts.swift:478 accepts the claim only at daysLeft == 0), but the player can only leave. Lead to decide whether this is wanted — Smallest repair: if it is not wanted, show Button("mp.common.reload", action: nativeReload) under the wait hint when nativeSlowDaysLeft == nil.
  Checked, no fault found: the barter and mixer explicit inits match both call sites (NativeGameKitsC.swift:39, :44) and the test call sites, with defaults for cooldownLeft, makeAudio and reload; kits_c now has 3 "reload: nativeReload)" as the changed contract check expects; the estimate, hidden object and mixer reload use the existing nativeReload; HiddenObjectEmptyScene is not referenced anywhere else; new key playkit.scratch.notSubmitted (en "Scratched open. Not submitted yet.", zh "已刮开，还没提交") is in no other open PR; the existing keys playkit.review, playkit.imageGated, mp.common.reload and playkit.slow.waitCta are present; the scratch re-send payload max(threshold, progress) stays inside the contract (0 < progress <= 1, Core/PlayKitScreenContracts.swift:499); the scratch card still goes through the review sheet, and only countdown moves to direct write (START_CHALLENGE / SUBMIT_COUNTDOWN via nativeWriteDirect, same frozen review and write path). No contract check under Tests/ContractChecks pins a removed string (base and head grepped). No CheinDesign or HTML game file is touched, no colour change, no gate change.
- Tests that must be green: NativeGameSparseTaskTests (testSlowTaskClaimIsAcceptedWhenTheButtonIsUsable, testEstimateWithoutARangeOffersTheReload, testHiddenObjectWithoutAUsablePictureOffersTheReload, testMixerWithoutTracksOffersTheReload, testScratchCardKeepsItsButtonUntilTheRevealIsAccepted, the barter and mixer publish tests), NativeGameSensorKitTests.testTimedKitsWithoutAFirstRowPublishTheirButton, CoreTests PlayKitBarterMixerTests, Tests/ContractChecks/test_games_kits_a_1224.py (test_countdown_starts_on_the_first_tap and the reload count check)
- Lead should look at: App/NativeR2/Games/NativeGameSortKits.swift:629-685, App/NativeR2/Games/NativeGameKitsC.swift:339-345 and :559-567, App/NativeR2/Games/NativeGameBarterMixerKits.swift:24-31 and :231-288, App/NativeR2/Games/NativeGameKitsB.swift:169-177, App/NativeR2/Games/NativeGameScreenHost.swift:25
- Shared with other PRs: Tests/AppUnitTests/NativeGameSparseTaskTests.swift — 1349 (contained), same functions yes (1370 rewrites 1349's slow task, scratch, barter and mixer tests and its makeModel helper); Tests/ContractChecks/test_games_kits_a_1224.py — 1329, 1375 (they add test_a_tick_redraws_only_the_clock near line 81; 1370 changes a line in another test at about line 209 and appends a new test at the end; same function no); Resources/Localizable.xcstrings — many PRs, 1370 adds only playkit.scratch.notSubmitted (in no other open PR); Questify.xcodeproj/project.pbxproj and test plans Shard02-04 — only through the contained 1349 (1370's own commits do not touch them; 1379 also touches pbxproj).

## PR 1377
- Head: 72e2f9efa7136a77db8b86cefc4bd12d71ab8586  (branch ui/games-fix-deadtriggers-1226)
- Base: origin/ui/batch-1222-b32 at 915faa21f
- Size: 5 files, +213 −82
- Files: App/MPGap/XmasHunt/XmasHuntEntry.swift, App/PlayCompletedHistorySection.swift, App/PlayJourneyContentViews.swift, App/PlayerGapViews.swift, Tests/ContractChecks/test_games_deadtriggers_1226.py (new)
- Commits:
  - 7081b8a7f Play and home parts that never loaded: a host in the first state (F25 Christmas card, F28 completed chapters, F29 team trail, F34 egg bubbles)
  - 72e2f9efa Contract check for the four repaired parts: match a Group, not a DisclosureGroup
- Proposal: QUESTION
- Faults / questions:
  1. ask in private — App/PlayerGapViews.swift
  2. [CERTAIN] App/PlayJourneyContentViews.swift:313 — the new PlayAmbientTracking modifier is applied nowhere (git grep at pr/1377: only its definition and the new contract check). PlayAmbientView lost its locationSource parameter, which no caller passed at base either (App/PlayExperienceView.swift:801). The egg bubble is only set from JourneyAmbientCoordinator.accept, which only track() calls (Core/JourneyAmbientCoordinator.swift:87-103). So the F34 part of the commit (the bubble timer) cannot be reached, and the modifier is unused code. Nothing new sends location — Smallest repair: drop PlayAmbientTracking from this PR, or say in the commit that it is not wired. Wiring it is a separate change that needs the lead's privacy check.
  Checked, no fault found: XmasHuntEntrySection shows nothing when the catalog or isLive is missing, a skeleton row with the check while live is nil, and no card when the check says no. The resume is read again on the entry row's onAppear (coming back). PlayCompletedHistorySection: PlayHistoryScope is Equatable (Core/PlayRuntimeGap.swift:435) and so valid as a task id. Without a client or after a failed read the answer is stored as nil, and nothing is drawn, the same as at base. An owner change gives a new scope, so the task runs again. Keys nativeR2.mapHome.loading, playx.loading and playHistory.chapter exist. cySkeletonShimmer is in App/DesignSystem (not CheinDesign, unchanged). Tests/ContractChecks/test_o9_location_privacy.py still finds its strings in the TeamTrailSection slice. default-styling-baseline.json is not affected (no toggle change). No CheinDesign, HTML game or string-catalog change.
- Tests that must be green: Tests/ContractChecks/test_games_deadtriggers_1226.py (all 4), Tests/ContractChecks/test_o9_location_privacy.py, Tests/ContractChecks/test_location_purpose_text.py, XferWave2Tests (XmasResumeStore). No Swift test covers the four repaired hosts (only source checks).
- Lead should look at: App/PlayerGapViews.swift (ask in private), App/PlayJourneyContentViews.swift:288-326, App/MPGap/XmasHunt/XmasHuntEntry.swift:206-247, App/PlayCompletedHistorySection.swift:24-71
- Shared with other PRs: none (no file of 1377 is in overlap2.txt)

## PR 1383
- Head: 3123c542215a64bbe22ef92c2f7b583f8f3e765f  (branch ui/games-fix-playercommands-1226)
- Base: origin/ui/batch-1222-b32 at 915faa21f
- Size: 4 files, +257 −3
- Files: App/ReviewedPlayerWriteLeases.swift, Core/PlayTeamItemCommand.swift, Tests/AppUnitTests/ReviewedChinaLaunchCompositionTests.swift, Tests/CoreTests/PlayTeamItemCommandTests.swift
- Commits:
  - 3123c5422 Request gate: the player's own five game commands with their exact body
- Proposal: QUESTION
- Faults / questions:
  1. ask in private — App/ReviewedPlayerWriteLeases.swift
  Checked: none of the admitted command bodies carries a location or walk field.
- Tests that must be green: PlayPlayerCommandBodyTests (all 6, Tests/CoreTests/PlayTeamItemCommandTests.swift), PlayTeamItemCommandTests, PlayDirectorCommandBodyTests, ReviewedChinaLaunchCompositionTests.testPlayerGateAdmitsTheFiveOwnCommandsExactly and the edited player-grant test near line 898, Tests/ContractChecks/check_release_routes.py, Tests/ContractChecks/test_play_experience_contracts.py
- Lead should look at: App/ReviewedPlayerWriteLeases.swift (ask in private), Core/PlayTeamItemCommand.swift:55-102
- Shared with other PRs: App/ReviewedPlayerWriteLeases.swift — 1372 (1372 changes enum ReviewedPlayerReadRoute near lines 1783 and 1853; 1383 changes ReviewedProductionFormMutationRoute near lines 196 and 578; same function no); Tests/AppUnitTests/ReviewedChinaLaunchCompositionTests.swift — 1385 (1385 adds near line 569; 1383 edits line 898 and adds a test after line 1586; same function no)

## PR 1372
- Head: 8117cdbb6dcf5f7c039183424abe765c8b60ffbf  (branch pr/1372)
- Base: stacked on pr/1339 at 3f382f997 (pr/1339 is an ancestor of pr/1372); origin/ui/batch-1222-b32 at 915faa21f. Reviewed only the two own commits (diff pr/1339...pr/1372).
- Size: own commits 7 files, +117 −14 (whole PR against base incl. 1339: 10 files, +329 −101)
- Files: App/ChapterStoryView.swift, App/PlayExperienceView.swift, App/ReviewedPlayerWriteLeases.swift, Tests/AppUnitTests/ReleasePlayerServiceAuditTests.swift, Tests/ContractChecks/test_chapter_rich_text_accessibility.py, Tests/ContractChecks/test_games_story_pictures_1226.py (new), docs/release/receipts/cursor-1128-release-audit.md
- Commits:
  - c97d5f630 Story chapters: the three chapter calls pass the play page's picture reader
  - 8117cdbb6 Story pictures load in the released app, from the play picture hosts only
- Proposal: QUESTION
- Faults / questions:
  1. [CERTAIN] ask in private — App/ReviewedPlayerWriteLeases.swift
  2. [CERTAIN] App/PlayExperienceView.swift:409, 1078, 1717 — the released reader is the session's journeyNarrativeImageReader, and these three JourneyNarrativeView calls already passed narrativeImageReader before this PR. So pictures also start loading in Release on the journey narrative and ending pages, not only in the chapter story the commits name. The tests and the audit doc don't mention those pages. — Smallest repair: owner confirms those pages are meant too, or the commit/doc says so.
  3. [LIKELY] App/ChapterStoryView.swift:1661 — a picture whose address the app refuses (for example plain http) now stays on 插图暂不可用 for good, with no Retry. I did not check what addresses the server really sends. — Smallest repair: none if story pictures are always https on a play host; otherwise normalise the URL as other picture readers do before reading.
- Checks that passed on reading: no server address, key or email is added in code or tests (tests use the reserved example.test name and a host read from the configuration). The new name: argument and pictureName compile on reading (chapterPosition?.name and chapter?.title exist; ChapterStoryArtwork.name defaults to nil); both ChapterStoryArtwork call sites are updated. No Localizable.xcstrings change in the own commits.
- Contract checks: I ran the 53 ContractChecks files that read the changed files on both pr/1339 and pr/1372. They have the same 17 failures on both trees, so none is new. There are 4 more passes, from the new test_games_story_pictures_1226.py.
- Tests that must be green: ReleasePlayerServiceAuditTests (testReleaseCompositionEnumeratesPlayerServicesForChinaAndTheUnitedStates, testMerchantMoneySecurityAndAccountDeletionStayOff, testStoryPictureReaderRefusesEveryOtherHost, testStoryPictureReaderIsBuiltFromThePlayPictureHosts), Fix1128bPlayReleaseCompositionTests; Tests/ContractChecks/test_games_story_pictures_1226.py, test_chapter_rich_text_accessibility.py, test_games_play_story_1226.py
- Lead should look at: App/ReviewedPlayerWriteLeases.swift (ask in private); App/ChapterStoryView.swift:556, 1138, 1209, 1661; App/PlayExperienceView.swift:409, 825, 1677, 1700; Tests/AppUnitTests/ReleasePlayerServiceAuditTests.swift:284, 295, 469
- Shared with other PRs: App/ChapterStoryView.swift — 1339 (contained). Same function: yes. 1339 also changed ChapterStoryArtwork (its loading, offline and failed states), and the own commits change its body/.task and its two call sites on top of that.; App/NativeR2/Story/NR2StoryReaderParts.swift and Tests/ContractChecks/test_games_play_story_1226.py — 1339 only (not touched by the own commits); App/PlayExperienceView.swift — 1329, 1375 (own commits change only the three ChapterStoryView(...) argument lists; 1329/1375 change other functions in this file, no same function seen); App/ReviewedPlayerWriteLeases.swift — 1383. Same function: no. 1372 adds storyPictureReader and one sessionDependencies argument; 1383 changes the form-mutation route and adds playerCommandBody.; Resources/Localizable.xcstrings — listed in the overlap but not changed by the own commits.

## PR 1375
- Head: 012d895217c36a7357e7f279bc9acf0b03edd77b  (branch pr/1375)
- Base: origin/ui/batch-1222-b32 at 915faa21f. Stacked in part on 1329, which it does not contain whole: `git merge-base --is-ancestor pr/1329 pr/1375` is false. pr/1375 holds 1329's first two commits with the same shas (c52dc1e6b, 09868e90e) but not 1329's head commit 7cbc29af5 (a test-only fix). So merge-base(pr/1329, pr/1375) = 09868e90e. Own commits reviewed: diff 09868e90e..pr/1375.
- Size: 20 files, +1160 −364 against base (own commits: 7 files, +342 −46)
- Files: App/NativeR2/Games/NativeGameSensorKit.swift, App/NativeR2/Games/NativeGameTimedKit.swift, App/PlayDeviceTaskViews.swift, App/PlayExperienceView.swift, App/PlayHUD.swift, App/PlayHUDCharacterLine.swift, App/SessionPlayRuntimeView.swift, Core/PlayExperienceCoordinator.swift, Resources/Localizable.xcstrings, Resources/PlayTaskOutcome.xcstrings, Tests/AppUnitTests/NativeGameSensorKitTests.swift, Tests/AppUnitTests/PlayReadCompositionTests.swift, Tests/ContractChecks/test_games_fix_playpage_1226.py (new), test_games_kits_a_1224.py, test_games_kits_b_1224.py, test_games_play_truth_1224.py, test_games_station_1224.py, test_live_stop_page_hosts.py, test_play_task_outcome_journey.py, Tests/CoreTests/PlayReadCapabilityTests.swift
- Commits:
  - c52dc1e6b (shared with 1329) Play games: only the clock redraws while a timed or sensor game runs
  - 09868e90e (shared with 1329) Running play: check question survives a new route version; failed finish/skip/send says so; largest text
  - d60782179 Play page: a refresh keeps the map and the open stop sheet
  - 4f967b893 Play page: the replacement stop and the nearby route open
  - ed1b3c507 Play page: Play again loads the new run; team backpack and recording only where they work
  - 413a7d372 Play page: an English page no longer shows the server's Chinese reason
  - 012d89521 Play page: the nearby route opens the native event page, not the old one
- Proposal: FAULT
- Faults / questions:
  1. [CERTAIN] Tests/ContractChecks/test_native_ui_accessibility_semantics.py:46 (with App/PlayExperienceView.swift:2254) — the shared commit 09868e90e moved the send to `await model.submit(review)`. 1329 fixed this check in 7cbc29af5, but 1375 does not carry that commit, so test_adaptive_review_cancel_preserves_answer_and_consumes_submission_first is red on pr/1375 (ValueError). I ran it: it passes on base and on pr/1329 and fails on pr/1375. — Smallest repair: add 7cbc29af5 (rebase on pr/1329) or make the same one-line test change.
  2. [CERTAIN] App/NativeR2/Games/NativeGameSensorKit.swift:635 — same as 1329, from the same commit c52dc1e6b (the file is byte-identical to pr/1329). The drift line `if stage.phase == .running, stage.compass.driftHint {` lost its `!noData` condition, so with no compass samples, or no sensor, the drift retry/skip line shows next to the no-data line. — Smallest repair: `if stage.phase == .running, stage.compass.driftHint, !noData {`.
  3. [CERTAIN] App/NativeR2/Games/NativeGameTimedKit.swift:292 — same as 1329, from the same commit (file identical to pr/1329). The stopwatch label became `stopwatchStageSpoken ?? Text("playkit.challenge.clock")`, which drops the `kind == .stopwatch && running && elapsed >= 1000 ? "playkit.stopwatch.hidden"` branch. VoiceOver no longer says the time is hidden on a running stopwatch. — Smallest repair: put the hidden-label branch back in the new label.
  4. [CERTAIN] App/PlayExperienceView.swift:3142, 3159, 3161 — on a non-Chinese page, a refusal whose Chinese reason is not in BackendErrorCatalog.messages now gets nil and falls to Text("playx.error"), which reads "We couldn't confirm this. Refresh to check." That is the unknown-result sentence, shown under "This action wasn't accepted". So an English refusal loses its reason and reads as unknown. Before this PR that fallback was used only when there was no safe message. — Smallest repair: on that path show BackendErrorCatalog.generic.en (or a refusal-only line), not playx.error.
  5. [LIKELY] App/PlayExperienceView.swift:3115-3121 — the new non-offline kept-read notice uses roamRetained.readOnly ("刷新失败，以下是之前的结果。" / "Couldn't refresh. These are your earlier results.") plus a 重试 button. The rule's wording is 刷新失败，请重试. — Smallest repair: the lead decides whether this text counts; if not, use the key whose text is 刷新失败，请重试.
  6. [LIKELY] App/NativeR2/CityOrientation/CityOrientationPunchSheet.swift (scan button) with App/PlayExperienceView.swift:506 and 1215 — the stop sheet and the route button now stay open while the run is read again and after a failed read. The 扫码到达 button is disabled only during `.submitting`. A scan then runs model.review with interactionContext nil and ends in a review-refusal row, not a disabled button. I did not read PlayReviewRefusal for a nil context. — Smallest repair: disable the scan/arrive button while `model.isRereading || model.showsLastGoodRead`.
  7. [LIKELY] Core/PlayExperienceCoordinator.swift:489-490 — `loadNewRun` returns at once while phase is `.submitting`. PlayReplayNewRun.replay still returns true (the server started the new run), so the finished run stays on screen until a later read. — Smallest repair: none if a submit cannot overlap the finish page's 再玩一次; otherwise queue the reload.
- Checks that passed on reading: keepsRun needs the same loadedSession as currentSession(). The snapshot getter rechecks the session, so another account sees nothing during a re-read (also covered by testAnotherAccountOrAClosedRunClearsAtOnce). Writes stay closed during a re-read and on a kept read (phase `.loading`, and hasCurrentMediaSnapshot now adds `!showsLastGoodRead`). closesRun clears the run on a refusal, disabled, unsupported or unauthorized, and 402 still goes to the expired story. PlayReplayNewRun implements all four PlayThemeReplayBinding requirements, and `===` is valid because the protocol is AnyObject. PlayThemeReplayBridge.binding caches per session, scope and topic, so the store reuses one wrapper. These names exist: CheinRoutedPage(id:params:) (Fallback == EmptyView extension), MPParityDestination(route: .screen(page:query:)), LocaleDisplay.isChinese, BackendErrorCatalog.sentence(code:message:language:) and .generic.en, canRetryExactBranch. No server address, key or personal data is added: tests use the synthetic tokens and example.test.
- Localizable.xcstrings: one key added, playx.run.end.failed (en "The run didn't end. Refresh and try again.", zh-Hans "没有结束，刷新后再试"). It comes from the shared commit 09868e90e, so 1329 has it too. The own commits add no key. They use the existing keys roamRetained.readOnly, action.retry and playx.error.
- Contract checks: I ran the 40 ContractChecks files that read PlayExperienceView, SessionPlayRuntimeView or PlayExperienceCoordinator, on pr/1329 and pr/1375. The only new failure is test_native_ui_accessibility_semantics.py::test_adaptive_review_cancel_preserves_answer_and_consumes_submission_first (fault 1). The other 16 failures also fail on pr/1329.
- Tests that must be green: PlayReadCapabilityTests (testOfflineReload… existing, testSameRunStaysOnScreenWhileItIsReadAgain, testAnotherAccountOrAClosedRunClearsAtOnce, testANewRunClearsTheOldOneBeforeItsReadAnswers, testKeptReadWithAnUnsettledSubmissionIsNotACurrentRead), NativeGameSensorKitTests, PlayReadCompositionTests, RuntimeDependencyAppTests (QA410ReplayStub); Tests/ContractChecks/test_games_fix_playpage_1226.py, test_native_ui_accessibility_semantics.py, test_games_station_1224.py, test_live_stop_page_hosts.py, test_games_kits_a_1224.py, test_games_kits_b_1224.py, test_games_play_truth_1224.py, test_play_task_outcome_journey.py
- Lead should look at: Core/PlayExperienceCoordinator.swift:340, 361, 475, 489, 505; App/PlayExperienceView.swift:506, 517, 559, 1215, 1462, 2197, 2575, 3115, 3142; App/SessionPlayRuntimeView.swift:44, 150, 165; App/NativeR2/Games/NativeGameSensorKit.swift:635; App/NativeR2/Games/NativeGameTimedKit.swift:292; Tests/ContractChecks/test_native_ui_accessibility_semantics.py:46
- Shared with other PRs: App/NativeR2/Games/NativeGameSensorKit.swift, App/NativeR2/Games/NativeGameTimedKit.swift, App/PlayDeviceTaskViews.swift, App/PlayHUD.swift, App/PlayHUDCharacterLine.swift, Resources/PlayTaskOutcome.xcstrings, Tests/AppUnitTests/NativeGameSensorKitTests.swift, Tests/AppUnitTests/PlayReadCompositionTests.swift, Tests/ContractChecks/test_games_kits_b_1224.py, test_games_play_truth_1224.py, test_play_task_outcome_journey.py — 1329. Same function: yes. The content is identical to pr/1329 (`git diff pr/1329 pr/1375` over these files is empty), from the same commits. Tests/ContractChecks/test_games_kits_a_1224.py — 1329 (identical) and 1370 (not read). Tests/ContractChecks/test_live_stop_page_hosts.py — 1329. 1375 changes the same check-runtime task-id assertion that the shared commit touched, adding `model.phase == .loading ? nil :`. App/PlayExperienceView.swift — 1329 (shared commits identical; the own commits change other functions: load-state gates, closeRunPages, PlayKeptReadNotice, PlayExperienceIssueView.reason, the station host) and 1372 (1372 changes only the three ChapterStoryView(...) argument lists; 1375 does not touch them; same function: no). Resources/Localizable.xcstrings — 1326 1327 1329 1335 1339 1345 1370 1372 1373 1382 1389. The only key here is playx.run.end.failed, also in 1329; I did not check the other PRs for the same key.

## PR 1373
- Head: 8c3b9ba8de7ff34617427b7c28e57008f45e526f  (branch ui/games-fix-retries-1226, name from its merge commits; ref pr/1373)
- Base: stacked on pr/1335 (c35b7f9ce, first parent) + merge of pr/1326 (2d415afdc) + merge of pr/1345 (23fe95f65); origin/ui/batch-1222-b32 at 915faa21f. Both merges (fcb8f9e63, 6b644cf73) are clean: `git show --cc` is empty, so they hold no conflict edits.
- Size (own commits only): 9 files, +361 −30 (whole PR against the base: 43 files, +2028 −782)
- Files (own): App/NativeR2/CityOrientation/CityOrientationFinishSummaryView.swift, App/PlayAudioClipView.swift, App/PlayRetentionLayer.swift, Core/CityRetentionService.swift, Core/PlayAudioClipSensor.swift, Resources/Localizable.xcstrings, Tests/CoreTests/CityRetentionTests.swift, Tests/CoreTests/NewGameTypesAndAudioClipTests.swift, Tests/ContractChecks/test_games_fix_retries_1226.py (new)
- Commits (own):
  - b3960208c Play: a retry keeps one request id, a failed upload keeps the recording, no made-up end time
  - 8c3b9ba8d Contract checks for the retry repairs of a play
- Proposal: FAULT
- Faults / questions:
  1. [CERTAIN] Core/PlayAudioClipSensor.swift:160-167 (send catch) with :154 and :71 — the case is an upload that the server refuses. That covers `PlayExperienceError.rejected(code, msg)` from uploadOSS code != 200, `.disabled` (media upload off), `APIError.invalidRequest`, and a non-https url (invalid_media_url, :154). In each case the clip is kept, so `canResend` is true. The page then shows "Couldn’t send" / "Your recording is kept…" with a Send again button (App/PlayAudioClipView.swift:137-141, :167). Sending the same bytes again gets the same refusal: the retry is dead, and the server's reason is never shown. Only unauthorized and staleSession drop the clip. — Smallest repair: keep the clip only for no answer, unknownResult (5xx) and malformed. For `.rejected`, `.disabled`, `APIError` and invalid_media_url, drop it and show the refusal line (on the Chinese page through PlayServerReason.sentence).
  2. [LIKELY] Resources/Localizable.xcstrings:281476 playx.audioClip.kept — en "Your recording is kept. Leaving this page deletes it." / zh 录音已保留，离开本页会删除. This is an explanation line, and the rule asks for short copy without explanations. Lead decides — Smallest repair: drop the second clause (en "Recording kept", zh 录音已保留).
  3. [LIKELY] Core/CityRetentionService.swift:189 with :265 — HTTP 429 or business code 429/423 (busy, try later) is below 500, so it settles the request id and the next try gets a new id. Harmless if the server did not store the report. I did not read the server, so I cannot say whether 4xx busy codes store anything — Smallest repair: none needed unless the server stores on 429; if it does, keep the id for 429 too.
- Not faults (checked): PostGameFeedbackDraft is Equatable and trims content in init, so " 门关了 " equals "门关了" as the test expects. CityRetentionService is made in one place only (App/CityRetentionBridge.swift:17) and gets `.shared` by default. The test transport has `status` and `replies`. PlayReportIssueSheet has one caller (PlayRetentionLayer.swift:55), and its labels match the new init. PlayAudioClipModel and the test class are both on the main actor, so `reset()` inside the upload closures compiles. PlayExperienceError is Equatable. The removed identifier nativeR2.city.finish.datePlace is not used by any test at the base or at the head. The new keys action.cancel, delete, deleteAsk, kept, phase.notSent and sendAgain exist in en and zh, and no English value contains Chinese. The recording stays in memory only (the contract check pins this).
- Earlier items from the contained PRs (own commits neither touch nor fix them; all still at pr/1373):
  - 1326 PlayThemeRecordsView.swift:55 `.refreshable { await model.open() }` empties rows before the read — KEPT.
  - 1345 CityOrientationRunView.swift:785 `.buttonStyle(.borderless)` — KEPT. tools/check_design_lint.py still reports it (system button style 1 > baseline 0).
  - 1345 CityOrientationPunchSheet.swift:219 `else if model.snapshot == nil` skeleton after a failed refresh — KEPT.
  - 1335 server/author text on the English page, PlayRecoveryViews.swift:132 and PlayTaskSummaryView.swift:165 (answerWrong branch) — KEPT.
  - 1335 PlayRetentionLayer.swift:72 `.foregroundStyle(.orange)` on car.fill (also :85 sparkles) — KEPT. The own commit edits this file (the PlayReportIssueSheet stored properties and init) but not these lines.
- Strings keys (Resources/Localizable.xcstrings), added: playx.audioClip.delete (Delete recording / 删除录音), playx.audioClip.deleteAsk (Delete this recording? / 删除这段录音？), playx.audioClip.kept, playx.audioClip.phase.notSent (Couldn’t send / 没有发送成功), playx.audioClip.sendAgain (Send again / 再次发送). None changed or removed. None of these keys exists in pr/1326, 1327, 1329, 1335, 1339, 1345, 1370, 1372, 1375 or 1382.
- Tests that must be green: CityRetentionServiceTests.testFeedbackRetryKeepsItsRequestIDUntilTheServerAnswers; NewGameTypesAndAudioClipTests.testFailedUploadKeepsTheClipUntilTheServerAcceptsIt, testKeptClipIsDeletedOnDiscardAndWhenTheSessionIsOver, testAnUploadThatEndsAfterTheClipWasDeletedChangesNothing, testATooShortClipIsNotOfferedAgain, testAudioClipConfigurationAndModelEnforcesMinimumAndProducesPayload (Swift, not run). Contract checks run on an export of the head: test_games_fix_retries_1226.py, test_games_play_finish_1226.py, test_games_orient_1226.py and test_games_play_items_1226.py all pass (40). Also run: test_activity_registration_parity_w2_06, test_games_play_truth_1224, test_games_station_1224, test_club_review_refresh, test_template_qa_answer_selection, test_play_branch_history, test_qa382_qa096_play_hint_and_request_number, test_reference_chat_task, test_live_stop_page_hosts, test_design_system_component_contracts. Their pass/fail counts are the same at the head and at the contained merge 6b644cf73, so the own commits turn nothing red. The design lint output is identical at both (red already from 1345 and the base). No test covers fault 1, a refused upload.
- Lead should look at: Core/PlayAudioClipSensor.swift:154, :160-167, App/PlayAudioClipView.swift:137, :167, Core/CityRetentionService.swift:79-104, :189, :265, App/PlayRetentionLayer.swift:192-205
- Shared with other PRs: App/PlayAudioClipView.swift — 1326 (and 1382, 1389, which contain it); same function yes (body). App/PlayRetentionLayer.swift — 1335 (and 1389); 1335 changed PlayReportIssueSheet body/send, 1373 changes only its stored properties and init, so not the same function. CityOrientationFinishSummaryView.swift — 1345 (and 1389); 1345 changed the medal row and the leaderboard button, 1373 changes the header in body and removes finishedAt/dateAndPlace, so not the same lines. Resources/Localizable.xcstrings — 1326, 1327, 1329, 1335, 1339, 1345, 1370, 1372, 1375, 1382, 1389; same keys no. Core/CityRetentionService.swift, Core/PlayAudioClipSensor.swift, Tests/CoreTests/* and test_games_fix_retries_1226.py — only 1389, which contains this PR.

## PR 1389
- Head: 8ac55ccb1e6aa6f2c113e219066a23b307c23a58  (branch name not in the fetched refs; ref pr/1389)
- Base: stacked on pr/1373 at 8c3b9ba8d (which contains pr/1326, pr/1335 and pr/1345); origin/ui/batch-1222-b32 at 915faa21f
- Size (own commit only): 7 files, +26 −16
- Files: App/NativeR2/Games/NativeGameHintSheet.swift, App/PlayHelpLadderPanel.swift, App/PlayNodeDetailView.swift, App/PlayRecoveryViews.swift, App/PlayRetentionLayer.swift, App/PlayTaskSummaryView.swift, Tests/ContractChecks/test_games_play_finish_1226.py
- Commits: 8ac55ccb1 Play: a refusal never shows a code or a technical text
- Proposal: FAULT (raised from the reader's QUESTION: a CERTAIN item breaks a listed rule)
- Faults / questions:
  1. [CERTAIN] App/PlayRuntimeGapViews.swift:13 (PlayServerReason.sentence, from 1326) via Core/PlayerSafeMessage.swift:9 — every refusal and notice line that this PR switches over now accepts a server sentence of up to 120 characters on the Chinese page. That covers NativeGameHintSheet:216/219/228/230, PlayHelpLadderPanel:299/302/401/403, PlayNodeDetailView:225, PlayRecoveryViews:133, PlayRetentionLayer:280 and PlayTaskSummaryView:165. The rule is at most 80. This is better than before: PlayServerText.shown had no cap and let codes and technical text through. — Smallest repair: in PlayServerReason.sentence, return nil when the text is longer than 80 characters (the own line then shows).
  2. [CERTAIN] App/PlayRecoveryViews.swift:133 and App/PlayTaskSummaryView.swift:165 — the commit rewrites both lines but keeps `refusal.answerWrong ? refusal.message : …`. So a wrong-answer text from the server or author is still shown raw: on the English page in Chinese, and on the Chinese page with no code/length filter. This is the 1335 item, and it is KEPT. Tests/AppUnitTests/PremergeScreensViewModelTests.swift:293-300 pins it: on the en page the expected detail is "答案不正确". Lead decides whether author answer text counts as a server sentence — Smallest repair: `PlayServerReason.sentence(refusal.message, locale:) ?? <own wrong-answer line>` for both branches, and change the test to expect the English own line on en.
  3. [LIKELY] No Swift test covers PlayServerReason.sentence (on the Chinese page: a code, an English technical text, more than 80 characters; on the English page: nil). The only coverage is a source check in the contract test (test_a_refusal_never_shows_a_code_or_a_technical_text) — Smallest repair: add three asserts next to PlayThemeRecordsPaginationTests.swift:139-142.
- Behaviour change (checked, no fault): on the English page, an English server notice or refusal used to be shown (PlayServerText.shown kept text without Chinese). It now always gives the own line. PlayServerText stays only for author texts: hint tag, lock text, lockReason. LocaleDisplay.isChinese and AppLanguage.interfaceIsChinese are the same test (ChannelDiscordMessaging.swift:3159), so these pages do not mix two language rules.
- Earlier items (state at pr/1389):
  - 1326 PlayThemeRecordsView.swift:55 refreshable empties rows — KEPT (file unchanged from pr/1326).
  - 1345 CityOrientationRunView.swift:785 `.buttonStyle(.borderless)` — KEPT; the design lint still reports it.
  - 1345 CityOrientationPunchSheet.swift:219 skeleton stuck after a failed refresh — KEPT (file unchanged from pr/1345).
  - 1335 server text on the English page (PlayRecoveryViews/PlayTaskSummaryView) — PARTLY FIXED. Non-wrong-answer refusals now give the own line on English. The answerWrong branch is KEPT (fault 2).
  - 1335 PlayRetentionLayer.swift:72 orange car icon (and :85 sparkles) — KEPT. This PR edits only :280 in that file.
  - 1373 fault 1 (a refused audio upload is kept and offered again without its reason) — KEPT; this PR does not touch PlayAudioClipSensor or PlayAudioClipView.
- Strings: Localizable.xcstrings not touched by this commit. Keys come from 1373 below: playx.audioClip.delete, deleteAsk, kept, phase.notSent and sendAgain.
- Tests that must be green: Tests/ContractChecks/test_games_play_finish_1226.py (test_server_reason_in_chinese_own_line_otherwise, new test_a_refusal_never_shows_a_code_or_a_technical_text). On an export of the head this file, test_games_fix_retries_1226, test_games_orient_1226 and test_games_play_items_1226 pass (41). test_qa382_qa096_play_hint_and_request_number, test_play_branch_history and test_reference_chat_task have the same counts as at pr/1373, and the design lint output is identical to pr/1373. Swift (not run): PremergeScreensViewModelTests.testServerReasonStaysInChineseAndGivesWayInEnglish stays green (the Chinese msg falls back to the own line on en), and so do testPlayTaskCardWrongAnswerHasNoRequestNumberAndUnknownStillChecksFirst and PlayThemeRecordsPaginationTests.testServerReasonIsShownInChineseOnlyAndNeverAsACode.
- Lead should look at: App/PlayRuntimeGapViews.swift:13, Core/PlayerSafeMessage.swift:9, App/PlayRecoveryViews.swift:133, App/PlayTaskSummaryView.swift:165, Tests/AppUnitTests/PremergeScreensViewModelTests.swift:300
- Shared with other PRs: App/PlayRecoveryViews.swift, PlayTaskSummaryView.swift, PlayNodeDetailView.swift, PlayHelpLadderPanel.swift, NativeR2/Games/NativeGameHintSheet.swift and test_games_play_finish_1226.py — 1335 (and 1373, which contains it). Same function yes: 1335 wrote these very refusal lines and the contract test. App/PlayRetentionLayer.swift — 1335 and 1373. Same function as 1335: yes (PlayReportIssueSheet send catch). Same as 1373: no (1373 changed the stored properties and init). The other files on the overlap list for 1389 come only from the contained PRs.

## PR 1374
- Head: 95ad3f15d4543c559b93bdb7d8edfa5dcdaef78f  (branch ui/u3-allin4-refund-1226, per its merge commit)
- Base: stacked. origin/ui/batch-1222-b32 at 915faa21f. It contains origin/ui/u3-allin-orders-1226 (1faef9cef; git merge-base --is-ancestor: yes). It also contains PR 1348's content: own merge 7cb7fbdc4 has the same two parents (1faef9cef, 01a91d2b0) as the re-fetched pr/1348 head ec3e0f972, and git diff pr/1348 7cb7fbdc4 is empty. pr/1348 itself is not an ancestor (different merge commit, same tree). Reviewed only the own commits: git diff pr/1348 pr/1374.
- Size: whole PR vs base: 24 files, +1369 −91. Own part (pr/1348..pr/1374): 10 files, +771 −69
- Files (own): App/CheinDataL13OrdersLive.swift, L13Orders/{L13OrdersData,RefundView,StateGapCopy}.swift, Core/{OrderLifecycleContracts,OrderLifecycleCoordinator,OrderLifecycleProduction}.swift, Tests/AppUnitTests/VerificationPresentationAppTests.swift, Tests/ContractChecks/test_u3_allin4_refund_1226.py (new), Tests/CoreTests/OrderLifecycleProductionTests.swift
- Commits (own):
  - 7cb7fbdc4 merge origin/ui/u3-allin2-orderpages-1226 (= 1348 content)
  - 51a03525c a refused refund, and an old lock on this phone, are freed after a fresh read shows the order untouched (releaseRefusedRefund, releaseUntouched, refusedKeys, reservedAt)
  - a0d26c2c0 refund page shows only server figures (refundQuote, cancelRefundAmount, refundInfo.ratio/manualReview), reads again before the confirm, sends only if unchanged (expecting), shows the server answer (receipt); reason picker removed
  - 9c287c86e refund answer with INTERNAL_ERROR, UPSTREAM_UNAVAILABLE or retryable is unknown, not refused (unsettled)
  - 95ad3f15d code 200 is not refunded: MANUAL_REVIEW reads the case status; NO_REFUND says so
- Proposal: FAULT (raised from the reader's QUESTION: a CERTAIN item breaks a listed rule)
- Earlier 1348 findings:
  - Refused refund shown as 结果未知 (1348 old head App/CheinDataL13OrdersLive.swift:107): fixed in 1374. It contains orders-branch 1faef9cef. outcome() returns .refused with the reason when wasRefusedByServer (CheinDataL13OrdersLive.swift:155-157). 1374 also frees the refused lock when the read-back is unchanged. The re-fetched pr/1348 (ec3e0f972) now contains 1faef9cef too.
  - BundleRefundProgressModel turns every failure into .unavailable: NOT fixed. 1374 does not touch Core/BundleRefundProgressModel.swift. Lines 118-121 and 131-133 at the 1374 head still drop the server sentence.
- Faults / questions:
  1. [CERTAIN] CheinUI/Sources/L13Orders/RefundView.swift:409-422 with :214-221 — second read before the confirm dialog fails (timeout, 5xx). apply(.failed) sets live = "error", so the filled-in form is swapped for the 退款信息加载失败 page. That breaks "a failed pull keeps the page and says 刷新失败，请重试". — Smallest repair: in askSubmit, on .failed keep live "normal" and toast 刷新失败，请重试. Keep the apply(.failed) → "error" path only for the first read on open.
  2. [LIKELY] CheinUI/Sources/L13Orders/RefundView.swift:453 — successDetail returns CheinCopy(zh: message, en: message). receipt.message passes L13LiveText.reason(chinese: L13LiveText.chinese), and that reads Locale.preferredLanguages (CheinDataL13OrdersLive.swift:691). The page language comes from the in-app setting (App/QuestifyApp.swift:752, AppLanguage). With the phone set to Chinese and the app set to English, the English success page shows the Chinese server sentence. — Smallest repair: en: the page's own English line for that state (for example L13Copy.refundUnderway.en / manualReviewDetail.en), as quoteLine and closedReason already do.
  3. [CERTAIN] CheinUI/Sources/L13Orders/RefundView.swift:445-447, :486, :178 — a NO_REFUND answer (评估结果：不予退款) and a manual-review answer (尚未退款) are drawn on the success page: checkmark, CheinColor.success tint, and session.pulse(.success). A decided no-refund is a refusal shown as success. — Smallest repair: for receipt.noRefund, use a non-success result (no checkmark or success tint, no success pulse). For manualReview, consider the same.
  4. [QUESTION] Core/OrderLifecycleProduction.swift:479-489 (releaseUntouched), called from OrderLifecycleCoordinator.swift:260 on every load, including just opening the refund page. A cancel or refund lock from an earlier launch that never got an answer is freed once it is 15 minutes old, or at once when reservedAt is nil (every lock written by an older build), if one fresh read shows the order still cancellable or refundable. Before this PR the rule (doc at :62) was that only a server-paid read-back unlocks. Freeing the lock allows a second send. Lead: confirm that a refund the server accepted always changes registrationStatus, refundable or refundApplication at once (not after async processing), so a lost-answer refund cannot be sent twice.
  5. [LIKELY] Core/OrderLifecycleProduction.swift:366-371 — unsettled() takes any code other than 200, so an answer of code 401 or 403 with retryable true becomes 结果未知 instead of sign-in or access denied. refusal(in:) at :360 deliberately skips 401 and 403. — Smallest repair: also exclude 401 and 403 in unsettled().
- Tests that must be green: OrderLifecycleProductionTests.testRefusedRefundWithUnchangedOrderFreesLockAndSendsOnceMore, testOldLockIsFreedWhenAFreshReadShowsTheOrderUntouched, testOldLockStaysWhenTheOrderHasARefundApplication, testUnansweredRefundStaysLockedOnReloadAndWhileYoung, testRefundInfoKeepsManualReviewAndRatioAndToleratesOddValues, testCancelRefundAnswerKeepsCashRefundAmountOnlyAsANumber, testUnsettledRefundAnswerIsUnknownAndKeepsTheLock, testJournalNeverFreesAPaymentLock, testRefusedRefundSaysTheServerAnsweredAndTimeoutDoesNot, and the existing refused-cancel tests. VerificationPresentationAppTests.testRefundQuote* (5), testRefundReceiptKeepsOnlyTheServersFacts, testRefundReceiptCodeTwoHundredIsNotRefundedForManualReviewOrNoRefund, testRefusedRefundIsRefusedAndTimeoutIsUnknown. ContractChecks: test_u3_allin4_refund_1226.py (new), test_u3_dead_ends_b_1224.py RefundClosedManualTests (closedReason still contains order.facts?.refundDeadline: stays green), test_u3_look_orders_1224.py:49 (count 2 of the refundErrorDetail block: still 2), test_u3_native_orders_1224.py:113/196, test_u3_allin_orders_1226.py:39 (case .unknown body), test_u3_order_words_1224.py. No removed string (reason picker, justReason, reasonPlansShort, L13Fixtures.reasons) is pinned elsewhere in Tests/ContractChecks or CheinUI/Tests.
- Lead should look at: Core/OrderLifecycleProduction.swift:343, :366, :465-489; Core/OrderLifecycleCoordinator.swift:260-272, :353-359; App/CheinDataL13OrdersLive.swift:101-110, :115-149, :444-470; CheinUI/Sources/L13Orders/RefundView.swift:205-225, :409-440, :445-475; Core/BundleRefundProgressModel.swift:118-133
- Pass sale: none. The own commits touch no pass or bundle sale code. The pass code in the 1348 part is a refund (BundleRefundClient), not a sale.
- Shared with other PRs:
  - PR 1348 (all 22 overlap files): 1374 contains 1348's tree, so they do not conflict (git merge-tree --write-tree pr/1348 pr/1374: clean). Same functions changed: yes. OrderLifecycleProduction send() (1348 moved the 2xx refusal read; 1374 adds the unsettled check before it), the dispatch catch that calls releaseRefusedCancel (1374 adds releaseRefusedRefund next to it), and OrderLifecycleFileJournal.releaseRefused (from ordercore, now also takes refund). CheinDataL13OrdersLive.runLifecycle and outcome come from the orders branch, which both contain. The other overlap files (Components, CouponViews, L13Rows, OrderDetailView, TicketViews, L14*, BundleRefundClient, BNDRefundProgressModelTests, test_u3_allin2/ordercore/orders/native_orders checks) are 1348 content only, with no own change in 1374.
  - origin/ui/u3-allin-orders-1226: an ancestor of 1374.
  - PR 1379 — Core/OrderLifecycleContracts.swift: same function yes (both edit OrderLifecycleDetail.init(from:) and the RefundInfo area). git merge-tree --write-tree pr/1374 pr/1379: CONFLICT in Core/OrderLifecycleContracts.swift, where 1374's new RefundInfo meets 1379's new placeTime property. Resolution is simple: keep both.

## PR 1379
- Head: 03028fec5678c2d713ddf96a743a2da0a7e8f798  (branch feat/place-local-time-1226)
- Base: origin/ui/batch-1222-b32 at 915faa21f (not stacked)
- Size: 14 files, +539 −30
- Files: CheinUI/Sources/CheinRoute/{CheinPlaceTime (new),CheinZone}.swift, CheinUI/Tests/CheinRouteTests/{CheinPlaceTimeTests (new),CheinZoneTests}.swift, Core/{ActivityDetail,ActivitySummary,OrderLifecycleContracts,PlaceTimeFields (new),ProfileContracts,TicketWalletContracts,TopicContracts}.swift, Questify.xcodeproj/project.pbxproj, Tests/CoreTests/PlaceTimeFieldsTests.swift (new), tools/linux-core-harness/run.sh
- Commits:
  - 7c666f9ab CheinPlaceTime: one pure rule for times at the place (UTC field wins, else China text; IANA zone only; zone name only when the offset differs from the phone's); CheinZone.wallText reads through it
  - 3d997e5e2 Core: decode the optional timezone and …Utc fields (lenient) on ActivitySummary, ActivityTicket, TopicDetail, TopicTicket, TicketWalletTicket, ProfileOrder, OrderLifecycleDetail
  - 03028fec5 PlaceTimeFields.empty instead of .none; no local name shadows a function
- Proposal: QUESTION
- Faults / questions:
  1. [CERTAIN] "No new feature" rule. The PR adds decoding of seven new server fields to seven models (Core/PlaceTimeFields.swift) and a new public formatting rule (CheinUI/Sources/CheinRoute/CheinPlaceTime.swift). git grep finds no page or adapter that reads placeTime or CheinPlaceTime. The only caller is CheinZone.wallText, which keeps its old output (same pattern table, same trimming, Asia/Shanghai as before). So nothing changes on screen now. The code is dead groundwork for a new feature (place-local event times, plan us-event-timezone-20261224 step 5 part 1). — Lead decides whether groundwork with no visible change is allowed. If not, hold it until the feature is approved.
  2. [CERTAIN] Core/OrderLifecycleContracts.swift:65-66 — git merge-tree --write-tree pr/1374 pr/1379 conflicts here: 1379's new placeTime property sits right above the one-line RefundInfo that 1374 rewrites into a struct with its own init. — Smallest repair: whichever lands second keeps both (placeTime property plus 1374's RefundInfo).
- Compile reading: each model gets `public private(set) var placeTime: PlaceTimeFields = .empty`, set inside its existing init(from:). None of the seven structs is Encodable or has a memberwise init in use, so the default value covers every other path. Synthesized Equatable now includes placeTime (PlaceTimeFields is Equatable and Sendable). CheinPlaceTime is Foundation-only, and its statics are Sendable values (Locale, computed TimeZone). Style and Shown are Equatable and Sendable. No DEBUG-only names. Core/PlaceTimeFields.swift gets one PBXFileReference and one PBXBuildFile, the same as the other Core files (for example ActivitySummary.swift has one build file). The SwiftPM Core target and Tests/CoreTests take the new files by path. run.sh copies CheinPlaceTime.swift and its test into the Linux harness.
- Tests that must be green: CheinRouteTests CheinPlaceTimeTests (19 Swift Testing cases, for example placeZoneIsAnIanaRegionName, losAngelesWinterOnAChinaPhoneTheLocalDateIsTheDayBefore, nightTheClocksGoBackInLosAngelesBothOneThirtiesAreTold, chinaEventOnAPhoneInChinaLooksAsToday, olderServerWithoutTheFieldsGivesNothingSoThePageKeepsToday), CheinZoneTests including the new cheinZoneWallTextStillReadsChinaTimeThroughTheSharedReader, PlaceTimeFieldsTests (6), and the existing decoding tests of the seven models. ContractChecks: none references CheinPlaceTime, PlaceTimeFields or the removed CheinZone.wallPattern. test_w2_04_orders.py:131 (count of the detailFacts line in ProfileContracts) is still 1.
- Lead should look at: Core/PlaceTimeFields.swift:28-38, CheinUI/Sources/CheinRoute/CheinPlaceTime.swift:56-61, :80-85, :186-199, CheinUI/Sources/CheinRoute/CheinZone.swift:69-77, Core/OrderLifecycleContracts.swift:65-74
- Shared with other PRs:
  - Core/OrderLifecycleContracts.swift — PR 1374: same function yes (OrderLifecycleDetail.init(from:), plus the RefundInfo area next to it). Textual conflict, see fault 2.
  - Questify.xcodeproj/project.pbxproj — PRs 1349 and 1370: different entries (1379 adds only the PlaceTimeFields file ref, build file and two list lines). git merge-tree with pr/1349 and with pr/1370: both clean.

## PR 1378
- Head: 3d35b5783c01e864f3ffb95822f95821590d9b19  (branch pr/1378)
- Base: stacked on pr/1319 at 40166737b (pr/1319 sits on origin/ui/batch-1222-b32 at 915faa21f); own commits only, diff pr/1319..pr/1378
- Size: 7 files, +245 −5 (own commits)
- Files: App/SquareReportView.swift, Core/SquareReportCaseStore.swift, Core/SquareReportCoordinator.swift, Core/SquareReportService.swift, Tests/ContractChecks/test_square_report_contracts.py, Tests/ContractChecks/test_u3_allin4_report_1226.py (new), Tests/CoreTests/SquareReportOriginalRequestRecoveryTests.swift
- Commits:
  - 50c1dc825 report: a refused square report frees its target after the exact request read finds nothing
  - 3d35b5783 report sheet: show the server's refusal and offer the reasons again; honest lines for unknown and locked
- Proposal: QUESTION
- Faults / questions:
  1. [CERTAIN] Core/SquareReportCoordinator.swift:88 with App/SquareReportView.swift:197-203 — the second attempt after a refusal shows the old server sentence. Steps: report 1 is refused with a Chinese sentence, so refusals[key] is set and the target is freed. The user picks a reason again. confirm then runs the strict load (line 79) before line 88 clears the stored sentence. If that policy read fails with a business code or a 403, decode throws .rejected(code) before the claim, and isLocked stays false. The view takes the refusal branch and shows report 1's sentence as the reason for this failure. Smallest repair: clear refusals[key] at the top of confirm, before the load, rather than after journal.claim.
  2. [LIKELY] App/SquareReportView.swift:217 — .locked now reads 已提交过举报 / "You already reported this." But isLocked is also true when an earlier POST got no answer: the journal claim plus a stored original, with no receipt. The sheet then says "reported" without a server answer. Smallest repair: show 举报结果未确认 for .locked unless coordinator.receipt(target:identity:) is non-nil.
- Earlier readings (1319), as of pr/1378:
  - SocialActionCoordinator.refusal(target:) still has no caller for follow and chat start. KEPT: no Core/Social* file changes (git diff pr/1319 pr/1378 -- Core/Social* is empty).
  - A refused report (code 500) still passes its raw server message at App/IMConversationSafetyViews.swift:173 (`if let message, !message.isEmpty { serverMessage(message) }`). KEPT: neither that file nor Core/IMConversationSafety.swift is touched. The new square report path does filter its sentence through SocialActionRefusal(serverMessage:) (Chinese, at most 80 characters, no error or exception text) and shows it only on a Chinese page.
- Checked and OK: a refusal frees the target only when settlable (not retryable, errorCode not INTERNAL_ERROR or UPSTREAM_UNAVAILABLE). The exact requestId read must also return no row, with the account checked again after the read. releaseOriginal removes only the same intent. A found row is returned as the receipt and keeps the lock. A failed read or a changed account stays .unknown and locked. Non-2xx and missing answers stay .unknown as before. On an English page only 举报失败 / "Report failed" is shown. SquareGovernanceJournal.remove, SquareGovernanceJSON.bool, the SquareReportFixtureTransport.onRequest async closure and the 9901 fixture id all exist. SquareReportSubmitRefusal is internal, in the same module.
- Tests that must be green: SquareReportRefusalReleaseTests (5 new: testRefusedReportWithNoStoredRowFreesTargetAcrossRestartAndKeepsSentence, testRefusalWhoseRequestWasStoredIsTheReportAndKeepsTheLock, testInternalErrorAndRetryableRefusalsStayUnknownWithoutARead, testRefusalWithAFailedReadOrChangedAccountStaysLocked, testRefusalWithoutAChineseSentenceFreesTargetWithoutASentence), SquareReportOriginalRequestRecoveryTests, SquareReportTests, SquareReportHTTPAuthenticationTests, SquareReportReadPrivacyTests; test_u3_allin4_report_1226.py and test_square_report_contracts.py ran green at pr head, except test_reason_keyboard_cancel_localizations_and_synthetic_capture_hooks, which is already red at base (it looks for 'review = nil; self.reasonCode = nil; self.snapshot = nil' and squareReport.keyboardDone, which the view does not have) and is not caused by this PR; test_cb36_offline.py (green). No test covers fault 1 (a refusal followed by a failed policy read before the claim).
- Lead should look at: Core/SquareReportCoordinator.swift:72-131, Core/SquareReportService.swift:91-134, Core/SquareReportCaseStore.swift:46, App/SquareReportView.swift:186-225
- Shared with other PRs: the own files (App/SquareReportView.swift, Core/SquareReport*) are in no other open PR (overlap2.txt). The files the caller named (Core/Social*, Core/IMConversationSafety.swift, Core/SquareCommunityActionAccess.swift) come only from the contained pr/1319. 1378's own commits do not change them, so no function changes there. They are byte-identical in pr/1378 and pr/1381, because both contain pr/1319 and neither changes them. git merge-tree --write-tree pr/1378 pr/1381 is clean (tree ae7bdf674f52, exit 0).

## PR 1381
- Head: 153d2e5f5a369b52ce0385aaf5bcd675eecf97c1  (branch pr/1381)
- Base: stacked on pr/1343 at d90d19795 (pr/1343 contains pr/1319 at 40166737b and ui/u3-allin-messages-1226 at efe7695ea, all on origin/ui/batch-1222-b32 at 915faa21f); own commits only, diff pr/1343..pr/1381
- Size: 10 files, +295 −9 (own commits)
- Files: App/CheinDataL06MessagesLive.swift, CheinUI/Sources/L06Messages/ChatLive.swift, CheinUI/Sources/L06Messages/ChatView.swift, CheinUI/Sources/L06Messages/U3ChatLive.swift, Core/IMChatCardReport.swift, Core/MessagingContracts.swift, CheinUI/Tests/L06MessagesTests/U3ChatLiveTests.swift, Tests/ContractChecks/test_u3_allin4_chatcards_1226.py (new), Tests/CoreTests/CloudL5IMSquareTests.swift, Tests/CoreTests/MessagingContractTests.swift
- Commits:
  - b54a2e49f chatcards-1226: a route the server no longer shows opens nothing
  - c013a0ff9 chatcards-1226: a system notice opens the event, post, theme or ticket wallet it names
  - 03fcb86b9 chatcards-1226: review and takedown cards say what to do next and their task number
  - 361452e25 chatcards-1226: a team status card names its team
  - 153d2e5f5 chatcards-1226: tests for the system card targets, team name, follow-up and route
- Proposal: FAULT
- Faults / questions:
  1. [CERTAIN] CheinUI/Sources/L06Messages/U3ChatLive.swift:1689-1699 and :1670, fed by App/CheinDataL06MessagesLive.swift:1193 — the server's `result.followUp` sentence goes into both the zh and the en text of the card's detail. Nothing checks its length or whether it is Chinese, so an English page shows the raw Chinese server sentence, at any length. The test pins this at CheinUI/Tests/L06MessagesTests/U3ChatLiveTests.swift:1517 (`detail?.en == "…请通过客服提供审核任务编号补充材料。 Task no. 77"`). Smallest repair: in nextStep, put `follow` only into zh, and only when SocialActionRefusal(serverMessage:)-style rules pass (Chinese, at most 80 characters, no error text); en keeps only "Task no. N"; update the test.
  2. [CERTAIN] App/CheinDataL06MessagesLive.swift:1157 — a named notice with empty content gets the hard-coded title "活动通知". It goes out as plain text (zh == en), so an English page shows Chinese. Smallest repair: use "" so U3ChatLiveStore.untitled(.other) gives 通知 / Notice.
  3. [LIKELY] App/CheinDataL06MessagesLive.swift:1183 with CheinUI/Sources/L06Messages/ChatView.swift:1025 and ChatLive.swift:223-228 — a route the server no longer shows now has topicID nil. The bubble is still pressable and announces 查看路线或报名详情 / "View route or sign-up details", but the tap does nothing, so the control is dead. Before this PR it opened topic-detail. Smallest repair: for a route bubble with no topicID, use accessLabel = the bubble text and drop the tap (or, in live mode, do not wrap it in pressable's onTap).
- Earlier readings (1343), as of pr/1381:
  - A poll vote or end with no answer, followed by a failed read-back, is shown as a red failure. KEPT: App/CheinDataL06MessagesLive.swift is changed only at 1134 and 1149-1193 (the U3ChatLiveAdapter card mapping). The poll paths are unchanged, now at ~730-735, ~747-751 and ~801-805, and ChatPoll.swift is not touched.
  - A comment with no answer whose follow-up read fails replaces 暂时无法确认结果. KEPT: CheinUI/Sources/L06Messages/PostViews.swift is not touched; the same code is at 1532-1540.
  - The 1319 items, which reach 1381 through 1343, are also KEPT: Core/Social*, Core/IMConversationSafety.swift, Core/SquareCommunityActionAccess.swift and App/IMConversationSafetyViews.swift do not change in the own commits.
- Checked and OK: liveOpen counts only the system sender (0) and server ids. ACTIVITY_CANCELLED opens the ticket wallet, never the closed event. An ACTIVITY review result with a taskId opens nothing, and teamStatus or another cardType opens nothing. A boolean bizId is refused, and a foreign action is refused. positiveID is public and takes String? (card.result?.taskID is String?). MessagingMessage.senderID is Int? and extraJSON is String?. IMRouteCardProjection.topicID exists. The new U3ChatLiveCard init parameters have defaults, so the existing callers and samples still build. The routes activity-detail (context id), post-detail (context post, read at PostViews.swift:1292), topic-detail and ticket-wallet exist. LiveOpen is a separate enum, so no existing switch over Open needs a new case.
- Tests that must be green: CloudL5IMSquareTests.testLiveChatNoticeTargetsFollowTheServerIds, MessagingContractTests.testTeamStatusCardNamesItsTeamAndReviewCardKeepsItsFollowUp, U3ChatLiveTests systemCardsKeepTheirTargetAndSayWhatToDoNext (it must change with fault 1), test_u3_allin4_chatcards_1226.py, test_u3_allin_messages_1226.py, test_u3_allin2_community_1226.py, test_u3_qa523_1225.py, test_u3_allin_locks_1226.py. I ran these 5 Python checks at pr/1381: 31 passed. No Swift test covers the adapter route change (row 9) or notice() (App target); only source checks do.
- Lead should look at: App/CheinDataL06MessagesLive.swift:1131-1194, Core/IMChatCardReport.swift:123-152, CheinUI/Sources/L06Messages/U3ChatLive.swift:1661-1699, CheinUI/Sources/L06Messages/ChatLive.swift:223-246, CheinUI/Sources/L06Messages/ChatView.swift:677
- Shared with other PRs: every own file of 1381 that appears in overlap2.txt (CheinDataL06MessagesLive, ChatLive, ChatView, U3ChatLive, U3ChatLiveTests) is listed as 1343 1381 only. Same function as 1343: no. Comparing hunks, 1343 changes adapter lines 120-990, ChatLive 302-413, ChatView 715-733 and U3ChatLive up to 1450. 1381 changes adapter 1134-1164 (U3ChatLiveAdapter message/card mapping), ChatLive 224 (tapLive), ChatView 29 and 675 (L06Bubble, cardRow) and U3ChatLive 78-96 and 1645-1659 (U3ChatLiveCard, U3ChatLiveStore.bubble). Core/IMChatCardReport.swift, Core/MessagingContracts.swift, CloudL5IMSquareTests and MessagingContractTests are in no other open PR. The files the caller named (Core/Social*, Core/IMConversationSafety.swift, Core/SquareCommunityActionAccess.swift) are not changed by 1381's own commits or by 1343 over 1319. They come only from pr/1319 and are byte-identical in pr/1378 and pr/1381, so no function is changed there by 1378 or 1381. git merge-tree --write-tree pr/1378 pr/1381: clean, tree ae7bdf674f52, exit 0.

## PR 1382
- Head: c860d9ca2f23b550d4c938372aad4e825b76b01e  (branch pr/1382)
- Base: stacked on pr/1326 at 2d415afdc (contained), which sits on origin/ui/batch-1222-b32 at 915faa21f
- Size: own commit 8 files, +493 −40 (whole PR against base: 14 files, +1227 −320)
- Files (own): App/PlayTeamBackpackView.swift, App/PlayThemeBackpackView.swift, Core/PlayThemeBackpack.swift, Resources/Localizable.xcstrings, Tests/AppUnitTests/PlayThemeRecordsPaginationTests.swift, Tests/ContractChecks/test_games_fix_backpackactions_1226.py (new), Tests/ContractChecks/test_games_play_items_1226.py, Tests/CoreTests/PlayThemeBackpackTests.swift
- Commits:
  - c860d9ca2 Backpack: open a task's stop, choose a cost or outcome, clue pictures, exchange says it is a preview
- Proposal: FAULT
- Faults / questions:
  1. [CERTAIN] Tests/AppUnitTests/PlayThemeRecordsPaginationTests.swift:126-130 — `testTaskButtonOnlyWhereThePageCanFinishTheAction` (unchanged) still calls `PlayThemeBackpackView.runsHere(row(...))` with one argument; the commit changed it to `runsHere(_:opensStops:)` with no default (App/PlayThemeBackpackView.swift:297). The AppUnitTests target does not compile. Its line 128 also expects false for a cost row, which is now true. — Smallest repair: remove that test or rewrite it with `opensStops:` and the new expectations (cost rows true, OPEN_* rows true only with opensStops and a nodeId).
  2. [CERTAIN] App/PlayThemeBackpackView.swift:16 and :18 — the new `openStop` and `imageReader` are passed by no caller. Every PlayThemeBackpackView is built without them: App/PlayExperienceView.swift:909, :1103, :1558, App/PlayInPlayTools.swift:593, App/PlayThemeBackpackFixtureSupport.swift:24. In the app OPEN_QUEST/OPEN_OPERATION rows still draw no button, and clue pictures still show only the count. Two of the four things the commit message names do not reach the player. Only the cost/outcome sheet and the exchange preview line are live. — Smallest repair: pass `openStop:` (the play page's selectedNode setter) and the play page's approved `RetainedPublicImageReading` at those call sites, or drop those claims from the PR.
  3. [CERTAIN] carried from 1326, KEPT: App/PlayThemeRecordsView.swift:55 `.refreshable { await model.open() }`. `open()` (Core/PlayThemeRecords.swift:209) still sets `rows = []` before it reads, so a failed pull empties the page. This commit does not touch the file. — Smallest repair: as in 1326 (refresh swaps rows only on success and says 刷新失败，请重试).
  4. [CERTAIN] carried from 1326, KEPT: App/PlayTeamBackpackView.swift:19-20 `PlayTeamBackpackPage.reload`. A failed read still writes `.failed` over a loaded team view. The only exception is an open exchange sheet. The commit edits this file but not `reload`. — Smallest repair: as in 1326 (keep the loaded snapshot on failure and show 刷新失败，请重试).
- Notes (verified, no fault): the outcome/cost choice is taken off the coordinator once (`PlayThemeTaskChoice.confirm`), so a second tap sends nothing. A disabled or unaffordable option cannot be confirmed. Close is on the left (`.cancellationAction`). The sheet's confirm is off when a newer read removed the row. An unconfirmed command is resent unchanged through `gameplayFlow.retry`. No trade command is added (only a preview line). The `Clue.Block` init change (`imageCount:` to `images:`) has no other caller. `self.gameplay == nil` guards were removed, but no caller passes `gameplay:`, so this changes nothing today. The `playx.backpack.choice.changed` line is in CYColor.dangerText. It is a stale-state notice, so red fits only if that counts as an error (lead's call).
- Localizable.xcstrings keys (own commit): added playTeam.trade.previewOnly, playx.backpack.choice.changed, playx.backpack.choice.confirm, playx.backpack.choice.cost, playx.backpack.choice.outcome; values changed playTeam.trade.select (Choose exchange/选择交换 to Preview exchange/预览交换), playTeam.trade.title (Item exchange/物资交换 to Exchange preview/交换预览). Keys used and already present: playTeam.trade.team %lld, action.cancel, action.retry, media.destination.failed, media.destination.openImage, square.imageLoading, carousel.position %lld %lld, playx.backpack.clueImages %lld.
- Tests that must be green: PlayThemeRecordsPaginationTests (testAStopButtonNeedsAWayToOpenTheStop, testAnOutcomeIsConfirmedOnceAndADisabledOneNever, testAChosenCostIsResentWithTheSameActionID, testTaskButtonOnlyWhereThePageCanFinishTheAction — the last one does not compile now), PlayThemeBackpackTests; Tests/ContractChecks/test_games_fix_backpackactions_1226.py, test_games_play_items_1226.py
- Lead should look at: Tests/AppUnitTests/PlayThemeRecordsPaginationTests.swift:126, App/PlayThemeBackpackView.swift:16, :18, :297, :308-321, App/PlayExperienceView.swift:909, :1103, :1558, App/PlayInPlayTools.swift:593, App/PlayThemeRecordsView.swift:55, App/PlayTeamBackpackView.swift:14-21
- Shared with other PRs: App/PlayTeamBackpackView.swift, App/PlayThemeBackpackView.swift, Tests/AppUnitTests/PlayThemeRecordsPaginationTests.swift, Tests/ContractChecks/test_games_play_items_1226.py — also 1373, 1389 (another reader covers those; same-function check left to them, but note the own commit rewrites `runsHere`, the task button and the clue block drawing); Resources/Localizable.xcstrings — 1326 1327 1329 1335 1339 1345 1370 1372 1373 1375 1389 (own keys listed above; checked 1373 and 1389: neither adds these keys); 1326 is contained, and the own commit changes `runsHere` and the task button code that 1326 also changed.

## PR 1385
- Head: 1fa6379651cbba4d5cd4b7ce3efef02da328a6d4  (branch pr/1385)
- Base: stacked on pr/1322 at 0332713c6 (contained; 1322 itself sits on origin/ui/u3-qa522-1225 at 5fd1a0e3e), all on origin/ui/batch-1222-b32 at 915faa21f
- Size: own commits 8 files, +204 −7 (whole PR against base: 10 files, +391 −34)
- Files (own): App/AppCompositionRoot.swift, App/ReviewedProductionRoutes.swift, App/SessionTopicSelfPlayView.swift, App/TopicPurchaseCheckoutView.swift, Core/TopicPurchaseCheckout.swift, Tests/AppUnitTests/ReviewedChinaLaunchCompositionTests.swift, Tests/ContractChecks/test_u3_allin4_seats_1226.py (new), Tests/CoreTests/TopicPurchaseCheckoutTests.swift
- Commits (own):
  - eba7af9cd Ticket wallet: the companion-seat claim reaches the server in Release
  - 69104c881 Theme checkout: no unbuyable seat products, and a failed product list offers 重试
  - 1fa637965 Contract check: seats all-in 4 1226
- Proposal: QUESTION
- Faults / questions:
  1. [CERTAIN] App/TopicPurchaseCheckoutView.swift:618-623 — carried from 1322, KEPT. A signed-out player or a 401 on promo apply still lands in the catch-all and reads 网络异常，请重试 / "No connection. Try again". The own commits do not touch `applyPromo`. — Smallest repair: as in 1322 (a sign-in line for no token or 401, or confirm the sheet cannot be reached without a token).
  2. [CERTAIN] App/TopicPurchaseCheckoutView.swift:527 with Core/TopicPurchaseCheckout.swift:325 — `seatProductsOpen` is a hard `false`, so `loadProducts` is never called. The new 票种加载失败 + 重试 state (:113-118, `retryCatalog` :512-516) and the throwing `loadProducts` in App/SessionTopicSelfPlayView.swift:25-29 cannot be reached in any build. The visible change is only that 双人票 / 小队票 are no longer listed. This is not a dead button (it never shows), but half of the commit "a failed product list offers 重试" never runs. — Smallest repair: none needed for 1.0. The lead should only accept that the retry path is untested by any live case. The Core test passes `seatProductsOpen: true` only for `listedTicketOptions`, not for the view.
  3. [LIKELY] ask in private — App/ReviewedProductionRoutes.swift (no location is sent)
- Checked, no fault: `TopicPurchaseQuoteFailure.failed` exists and is an Error. `loadProducts` is `(MainActor () async throws -> [...])?` in both TopicPurchaseFlowHost and TopicSelfPlaySheet, so the throwing closure compiles. A cancelled load returns without marking failure. `.task(id: catalogAttempt)` still runs on every appear. `listedTicketOptions` keeps the self-play pass only (`kind == .standard`). The test phone number 13800000000 is the usual dummy. No pass sale is added (the self-play pass row was there before). The contract checks naming TopicPurchaseCheckout, SessionTopicSelfPlayView, ReviewedProductionRoutes, AppCompositionRoot or TicketWalletService (96 files) run the same on pr/1385 and pr/1322. The new test_u3_allin4_seats_1226.py passes 5/5. test_category_roam_registration.py errors on both, so that error comes from before this PR.
- Tests that must be green: ReviewedChinaLaunchCompositionTests.testShippedChinaSendsTheWalletSeatClaimAndReadForASignedInPlayer, .testSeatClaimPhoneRouteMatchesOnlyTheWalletClaim, the existing seat/lobby test (testShippedChinaAdmitsTeamLobbyAndSeatsWithBackendAuthContract); TopicPurchaseCheckoutTests.testSeatProductsThatCannotBeBoughtAreNotListed and the 1322 tests; ContractChecks test_u3_allin4_seats_1226.py, test_u3_allin_themecheckout_1226.py, test_u3_ticket_checkout_1224.py
- Lead should look at: App/ReviewedProductionRoutes.swift (ask in private), App/TopicPurchaseCheckoutView.swift:113, :524-540, :618-623, Core/TopicPurchaseCheckout.swift:325
- Shared with other PRs: Tests/AppUnitTests/ReviewedChinaLaunchCompositionTests.swift — 1383 and 1385, same function no (1385 adds two tests after line 569; 1383 changes a comment at :901 and adds testPlayerGateAdmitsTheFiveOwnCommandsExactly near :1589; both use the existing jsonRequest/assertClosed helpers unchanged). App/TopicPurchaseCheckoutView.swift, Core/TopicPurchaseCheckout.swift, TopicPurchaseCheckoutTests.swift and the two checkout contract checks — 1322 (contained); the own commits change `loadCatalog` and the head of `ticketScreen` and add `listedTicketOptions`. `ticketScreen` is the same function as 1322's ticket-row hunk (pr/1322 view lines about 143-180, at the end of `ticketScreen` and in `ticketRow`), but the lines are different and the merge is clean in the stack. `loadCatalog`, `listedTicketOptions` and the SessionTopicSelfPlayView closure were not changed by 1322.

## PR 1388
- Head: f924a90bb4d1be1196b9c2e776a5e4edc67297f0  (branch pr/1388)
- Base: stacked on pr/1354 at 708d3b5c9 (contained; re-fetched since the first reading, which was at d6d683990, and adds 708d3b5c9 contract checks), on origin/ui/batch-1222-b32 at 915faa21f
- Size: own commits 11 files, +301 −28 (whole PR against base: 25 files, +766 −62)
- Files (own): CheinUI/Sources/L12Passes/{LibraryScreen, Model, OrderScreen, ParticipationDetailScreen, ParticipationListScreen}.swift, CheinUI/Sources/L14Wallet/{L14Counterpart, L14Live, L14Model}.swift, CheinUI/Tests/L12PassesTests/PassTileTests.swift, CheinUI/Tests/L14WalletTests/L14LiveSampleTests.swift, Tests/ContractChecks/test_u3_allin4_walletfaults_1226.py (new)
- Commits (own):
  - c9abad23f passes: 重试 waits for the real read and plays no success haptic before an answer
  - b14610829 market-library: a refused read keeps the server's Chinese sentence
  - e25c1c1ee market-pass-order: a declined refund without a reason reads our own line
  - 7e32db336 invoices: a second 撤回 or 删除 confirm while the first runs sends nothing
  - eb77e6ad2 passes, wallet: sample data is built in Debug only
  - f924a90bb tests: contract checks and a Swift test for the walletfaults repairs
- Proposal: QUESTION
- Faults / questions:
  1. [CERTAIN] carried from 1354, KEPT: CheinUI/Sources/L12Passes/GiftScreen.swift:278. A refusal that has a reason not shown (English page, or a non-Chinese or long sentence) still reads codeBad "invalid or already used" / giftExpired, a reason the refusal does not give. :280 uses codeInvalid for no reason. The own commits do not touch GiftScreen.swift. — Smallest repair: as in 1354 (use the neutral line from :280 as the fallback).
  2. [CERTAIN] carried from 1354, KEPT: CheinUI/Sources/L01Frame/U3ChannelLiveData.swift:388 (mark read: `row?.unread == 0`) and :406 (delete: `row == nil`). If a new message arrives before the read-back, an applied mark-read or delete still counts as refused and is undone. The own commits do not touch the file. — Smallest repair: as in 1354 (compare the last message id/time, not unread == 0 or row presence).
  3. [LIKELY] CheinUI/Sources/L12Passes/LibraryScreen.swift:103-113 and ParticipationDetailScreen.swift:132-142 — the new `.cheinHaptic(.error, trigger: failedAgain)` in L12RetryStatus (LibraryScreen.swift:225-241) never fires on these two pages. On retry, `loadLive()` sets `live = "loading"` (Detail: when `feed == nil`, which holds in the error state). That removes this L12RetryStatus, and the read fails on a new one whose `failedAgain` is 0. Only ParticipationListScreen (quiet read, view stays) gets the error haptic. No success is shown, so the rule holds. The commit text is only partly met. — Smallest repair: none needed, or have the page report the failed retry itself.
- Pass sale: none. The own commits add no buy, quote, pay or order path. `passesSoldOnIOS` (App/MPParityKit.swift:25 = false; L12Live.passesSoldOnIOS) is unchanged against the base. The commit only moves sample products, orders, themes and records into DEBUG. In Release those lists are empty.
- Checked, no fault: in Release the Debug-only names are not used anywhere. Every Release use of L12Data.products/orders/themes/records and L14Fixture.titles/invoices/applyGroups/recentPoints/olderPoints/withdrawals/olderWithdrawals reads an array that exists in both branches. `product(_:)`/`record(_:)` and `detailInvoice`/the withdrawal pick use `.first` instead of `[0]`, so an empty Release list does not crash. `blankProduct`/`blankRecord` match the memberwise inits of L12Product/L12Record. `L14Fixture.counterpart` is now Optional, and its only reader (L14Model.swift:321) assigns it to an Optional. The balance view using withdrawable/pendingSettlement/lifetimeEarnings is drawn only with a counterpart and not live, so Release never draws it. All three L12RetryStatus callers return Bool. `.failed(let message)` binds `CheinLoad.failed(message:)`. L14 `writesInFlight` is cleared before the route-token guard, so a page left mid-write does not lock the id. The L14HeldWrites fake implements every L14WalletData requirement, and its test file is DEBUG-only. Contract checks naming L12Passes or L14Wallet (20 files) run the same on pr/1388 and pr/1354. The new test_u3_allin4_walletfaults_1226.py passes 8/8. No CheinDesign change.
- Tests that must be green: PassTileTests.unknownSampleIDsFallBackWithoutIndexing (and the 1354 refusal tests), L14WriteInFlightTests.secondCancelConfirmWhileTheFirstRunsSendsNothing, .secondDeleteConfirmWhileTheFirstRunsSendsNothing, L14LiveSampleTests; ContractChecks test_u3_allin4_walletfaults_1226.py, test_u3_allin_market_1226.py, test_u3_allin2_inbox_1226.py, test_look_wallet_1224.py
- Lead should look at: CheinUI/Sources/L12Passes/LibraryScreen.swift:70-71, :103-113, :225-241; OrderScreen.swift:136-140; ParticipationListScreen.swift:148-160; L14Live.swift:403-445; Model.swift:116-243; L14Model.swift:152-221; GiftScreen.swift:278; U3ChannelLiveData.swift:388, :406
- Shared with other PRs: OrderScreen.swift, ParticipationDetailScreen.swift, PassTileTests.swift — 1354 (contained). The own commits change `rejectLine` in OrderScreen, the same function 1354 changed (1354 brought in L12Live.reason there; 1388 drops the nil path). In ParticipationDetailScreen, 1388 changes only the retry closure, not the DEBUG-gated functions 1354 moved. PassTileTests gets an added test only. GiftScreen, U3ChannelLiveData, U3ChannelLivePage, Copy, L12PassesData, MarketScreen, PassScreen, CheinDataL12PassesLive, ChannelRedeemSource and the other overlap-list files are 1354's alone; 1388's own commits do not touch them. No other open PR.

