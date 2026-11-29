# Core test failures on ui/combined-r7 (coordinator Mac run, 11-29 04:03 UTC)

18628 tests executed, 62 failed assertions in 31 test cases. Each line: file:line, test, assertion message. Lane core-green fixes these (real bug → fix code; deliberate owner decision → update the test and cite the decision).

```
Tests/CoreTests/ChinaReviewedRouteCapabilityTests.swift:135: error: -[QuestifyCoreTests.ChinaReviewedRouteCapabilityTests testHiddenRoutesAreNotOfferedOnChinaOrWithoutAHost] : XCTAssertFalse failed - /api/map/public-layers
Tests/CoreTests/ChinaReviewedRouteCapabilityTests.swift:149: error: -[QuestifyCoreTests.ChinaReviewedRouteCapabilityTests testHiddenRoutesAreNotOfferedOnChinaOrWithoutAHost] : XCTAssertFalse failed
Tests/CoreTests/InboundLinkCatalogTests.swift:79: error: -[QuestifyCoreTests.InboundLinkCatalogTests testReviewedPagesOpenOrFallBack] : XCTAssertEqual failed: ("no navigation") is not equal to ("RoamSharedFootprintView")
Tests/CoreTests/MemberBenefitsLifetimeTests.swift:114: error: -[QuestifyCoreTests.MemberBenefitsLifetimeTests testOriginalPermissionMappingDoesNotInferEarningsFromRoleOrMissingFlags] : XCTAssertEqual failed: ("8") is not equal to ("9")
Tests/CoreTests/MerchantOfferWithdrawalUnifiedStoreTests.swift:100: error: -[QuestifyCoreTests.MerchantOfferWithdrawalUnifiedStoreTests testKnownHistoricalRootReadsExactScopeAndNeverAcknowledgesOrRewrites] : XCTAssertTrue failed: threw error "persistence"
Tests/CoreTests/MerchantOfferWithdrawalUnifiedStoreTests.swift:101: error: -[QuestifyCoreTests.MerchantOfferWithdrawalUnifiedStoreTests testKnownHistoricalRootReadsExactScopeAndNeverAcknowledgesOrRewrites] : XCTAssertTrue failed: threw error "persistence"
Tests/CoreTests/MerchantOfferWithdrawalUnifiedStoreTests.swift:103: error: -[QuestifyCoreTests.MerchantOfferWithdrawalUnifiedStoreTests testKnownHistoricalRootReadsExactScopeAndNeverAcknowledgesOrRewrites] : XCTAssertFalse failed: threw error "persistence"
Tests/CoreTests/MerchantOfferWithdrawalUnifiedStoreTests.swift:98: error: -[QuestifyCoreTests.MerchantOfferWithdrawalUnifiedStoreTests testKnownHistoricalRootReadsExactScopeAndNeverAcknowledgesOrRewrites] : XCTAssertEqual failed: threw error "persistence"
Tests/CoreTests/MerchantOfferWithdrawalUnifiedStoreTests.swift:99: error: -[QuestifyCoreTests.MerchantOfferWithdrawalUnifiedStoreTests testKnownHistoricalRootReadsExactScopeAndNeverAcknowledgesOrRewrites] : XCTAssertEqual failed: threw error "persistence"
Tests/CoreTests/OfflineRetryPackage63Tests.swift:623: error: -[QuestifyCoreTests.OfflineRetryPackage63Tests testMoneyAndPayoutWritesAreNotQueuedAndProductionHostIsRefused] : XCTAssertEqual failed: ("Optional(QuestifyCore.OfflineWriteQueueError.routeNotIdempotent)") is not equal to ("Optional(QuestifyCore.OfflineWriteQueueError.moneyWriteNeverAutoReplayed)")
Tests/CoreTests/OPTTriageClosureTests.swift:277: error: -[QuestifyCoreTests.OPTTriageClosureTests testCartCallSiteAbsenceCitesOWNOPT011] : XCTAssertEqual failed: ("["Core/ChinaReviewedRouteCapability.swift:2773", "Core/ChinaReviewedRouteCapability.swift:942", "Core/WalletCommerceSafety.swift:323", "Core/WalletCommerceService.swift:77", "Core/WalletCommerceSyntheticFixtures.swift:63"]") is not equa
Tests/CoreTests/OPTTriageClosureTests.swift:288: error: -[QuestifyCoreTests.OPTTriageClosureTests testCartCallSiteAbsenceCitesOWNOPT011] : XCTAssertTrue failed
Tests/CoreTests/OPTTriageClosureTests.swift:290: error: -[QuestifyCoreTests.OPTTriageClosureTests testCartCallSiteAbsenceCitesOWNOPT011] : XCTAssertTrue failed
Tests/CoreTests/OwnerDecisionGuardTests.swift:185: error: -[QuestifyCoreTests.OwnerDecisionGuardTests testOWND05cPayoutWritesSendNothingWhileClosedAndProductionRefusesThem] : XCTAssertTrue failed
Tests/CoreTests/PayoutReceiverClientTests.swift:132: error: -[QuestifyCoreTests.PayoutReceiverClientTests testChinaProductionRefusesEveryPayoutRouteUntilTheSwitchOpens] : XCTAssertFalse failed - api/club/settlement/mine
Tests/CoreTests/PayoutReceiverClientTests.swift:134: error: -[QuestifyCoreTests.PayoutReceiverClientTests testChinaProductionRefusesEveryPayoutRouteUntilTheSwitchOpens] : failed - api/club/settlement/mine
Tests/CoreTests/PayoutReceiverClientTests.swift:137: error: -[QuestifyCoreTests.PayoutReceiverClientTests testChinaProductionRefusesEveryPayoutRouteUntilTheSwitchOpens] : XCTAssertTrue failed
Tests/CoreTests/PlayModeLifecycleTests.swift:90: error: -[QuestifyCoreTests.PlayModeLifecycleTests testFreeEvidenceRejectsOrientationAnswerGPSAndSensorCommands] : XCTAssertThrowsError failed: did not throw an error
Tests/CoreTests/PlayReadCapabilityTests.swift:72: error: -[QuestifyCoreTests.PlayReadCapabilityTests testServerSpectatorMarkerDoesNotGrantRegistrationOrCompletion] : XCTAssertEqual failed: ("active") is not equal to ("registrationRequired")
Tests/CoreTests/PlayToolsSessionStatsTests.swift:48: error: -[QuestifyCoreTests.PlayToolsSessionStatsTests testElapsedFallsBackToStartedAtWithoutTheBoard] : XCTAssertEqual failed: ("ready(elapsed: nil, score: "17.5", rank: nil, provisional: true)") is not equal to ("ready(elapsed: Optional("12:34"), score: "17.5", rank: nil, provisional: true)")
Tests/CoreTests/PlayToolsSessionStatsTests.swift:51: error: -[QuestifyCoreTests.PlayToolsSessionStatsTests testElapsedFallsBackToStartedAtWithoutTheBoard] : XCTAssertEqual failed: ("ready(elapsed: nil, score: "17.5", rank: nil, provisional: false)") is not equal to ("ready(elapsed: Optional("1:02:03"), score: "17.5", rank: nil, provisional: false)")
Tests/CoreTests/PrivacyProtectionPageModelTests.swift:106: error: -[QuestifyCoreTests.PrivacyProtectionPageModelTests testDeviceGrantWithoutAServerRowIsReady] : XCTAssertTrue failed
Tests/CoreTests/PrivacyProtectionPageModelTests.swift:148: error: -[QuestifyCoreTests.PrivacyProtectionPageModelTests testUnknownEventIsNotZeroAndLiteralZeroStaysZero] : XCTAssertNil failed: "—"
Tests/CoreTests/PrivacyProtectionPageModelTests.swift:149: error: -[QuestifyCoreTests.PrivacyProtectionPageModelTests testUnknownEventIsNotZeroAndLiteralZeroStaysZero] : XCTAssertNil failed: "0"
Tests/CoreTests/PrivacyProtectionPageModelTests.swift:214: error: -[QuestifyCoreTests.PrivacyProtectionPageModelTests testMoneyWritesAndUsageRecordRouteStayOff] : XCTAssertEqual failed: ("Optional(QuestifyCore.ChinaReviewedRouteMark.liveInProduction)") is not equal to ("Optional(QuestifyCore.ChinaReviewedRouteMark.missing)")
Tests/CoreTests/PrivacyProtectionPageModelTests.swift:215: error: -[QuestifyCoreTests.PrivacyProtectionPageModelTests testMoneyWritesAndUsageRecordRouteStayOff] : XCTAssertTrue failed
Tests/CoreTests/ProfileContractTests.swift:116: error: -[QuestifyCoreTests.ProfileContractTests testOrderTeamStartedFollowsTheMiniProgramStartTime] : XCTAssertTrue failed
Tests/CoreTests/ProfileContractTests.swift:118: error: -[QuestifyCoreTests.ProfileContractTests testOrderTeamStartedFollowsTheMiniProgramStartTime] : XCTAssertTrue failed
Tests/CoreTests/ProfileContractTests.swift:119: error: -[QuestifyCoreTests.ProfileContractTests testOrderTeamStartedFollowsTheMiniProgramStartTime] : XCTAssertTrue failed
Tests/CoreTests/ProfileContractTests.swift:149: error: -[QuestifyCoreTests.ProfileContractTests testOrderDetailFactsFollowTheMiniProgramCard] : XCTAssertEqual failed: ("["金额待确认", "金额待确认"]") is not equal to ("["金额待确认"]")
Tests/CoreTests/PublicPlayTemplateReadRouteTests.swift:13: error: -[QuestifyCoreTests.PublicPlayTemplateReadRouteTests testInfoListAndHomeDataMatchTheDiscoveryServiceBodies] : XCTAssertTrue failed
Tests/CoreTests/PublicPlayTemplateReadRouteTests.swift:15: error: -[QuestifyCoreTests.PublicPlayTemplateReadRouteTests testInfoListAndHomeDataMatchTheDiscoveryServiceBodies] : XCTAssertTrue failed
Tests/CoreTests/PublicPlayTemplateReadRouteTests.swift:19: error: -[QuestifyCoreTests.PublicPlayTemplateReadRouteTests testInfoListAndHomeDataMatchTheDiscoveryServiceBodies] : XCTAssertTrue failed
Tests/CoreTests/ReadCoalescingPassTests.swift:29: error: -[QuestifyCoreTests.ReadCoalescingPassTests testOverlappingProfileOrdersShareOneSendThenALaterCallSendsAgain] : XCTAssertEqual failed: ("3") is not equal to ("2")
Tests/CoreTests/ReleaseMoneyWriteSwitchDerivationTests.swift:27: error: -[QuestifyCoreTests.ReleaseMoneyWriteSwitchDerivationTests testReleaseBuildKeepsCompileTimeConstants] : XCTAssertTrue failed - hostCancelRefund
Tests/CoreTests/ReleaseMoneyWriteSwitchDerivationTests.swift:27: error: -[QuestifyCoreTests.ReleaseMoneyWriteSwitchDerivationTests testReleaseBuildKeepsCompileTimeConstants] : XCTAssertTrue failed - payment
Tests/CoreTests/ReleaseMoneyWriteSwitchDerivationTests.swift:27: error: -[QuestifyCoreTests.ReleaseMoneyWriteSwitchDerivationTests testReleaseBuildKeepsCompileTimeConstants] : XCTAssertTrue failed - payout
Tests/CoreTests/ReleaseMoneyWriteSwitchDerivationTests.swift:27: error: -[QuestifyCoreTests.ReleaseMoneyWriteSwitchDerivationTests testReleaseBuildKeepsCompileTimeConstants] : XCTAssertTrue failed - refund
Tests/CoreTests/ReleaseMoneyWriteSwitchDerivationTests.swift:27: error: -[QuestifyCoreTests.ReleaseMoneyWriteSwitchDerivationTests testReleaseBuildKeepsCompileTimeConstants] : XCTAssertTrue failed - virtualGoods
Tests/CoreTests/ReleaseMoneyWriteSwitchDerivationTests.swift:27: error: -[QuestifyCoreTests.ReleaseMoneyWriteSwitchDerivationTests testReleaseBuildKeepsCompileTimeConstants] : XCTAssertTrue failed - withdrawal
Tests/CoreTests/RoamOfficialTasksTests.swift:63: error: -[QuestifyCoreTests.RoamOfficialTasksTests testUnavailableOrUnsignedSceneNeverReads] : XCTAssertTrue failed
Tests/CoreTests/RoamOfficialTasksTests.swift:64: error: -[QuestifyCoreTests.RoamOfficialTasksTests testUnavailableOrUnsignedSceneNeverReads] : XCTAssertTrue failed
Tests/CoreTests/SearchMapTests.swift:403: error: -[QuestifyCoreTests.SearchMapTests testCurrentAggregate401ExpiresOnlySignedInContext] : XCTAssertEqual failed: ("[QuestifyCore.GlobalSearchKind.merchant]") is not equal to ("[QuestifyCore.GlobalSearchKind.club, QuestifyCore.GlobalSearchKind.merchant]")
Tests/CoreTests/SignedInContentDetailTests.swift:114: error: -[QuestifyCoreTests.SignedInContentDetailTests testGuestTopicDetailDoesNotDispatchAndRoleABADropsLate401] : XCTAssertEqual failed: ("Optional(QuestifyCore.APIError.malformedResponse)") is not equal to ("Optional(QuestifyCore.APIError.unauthorized)")
Tests/CoreTests/SignedInContentDetailTests.swift:115: error: -[QuestifyCoreTests.SignedInContentDetailTests testGuestTopicDetailDoesNotDispatchAndRoleABADropsLate401] : XCTAssertTrue failed
Tests/CoreTests/SignedInContentDetailTests.swift:82: error: -[QuestifyCoreTests.SignedInContentDetailTests testActivityMalformedAndUnauthorizedEnvelopeStayErrors] : failed - {"code":"200","data":{"id":21,"name":"Wrong"}}
Tests/CoreTests/StripePayContractsTests.swift:119: error: -[QuestifyCoreTests.StripePayContractsTests testUSDQuoteChannelsCountAsAppChannels] : failed: caught error: "malformedResponse"
Tests/CoreTests/TopicTests.swift:58: error: -[QuestifyCoreTests.TopicTests testTopicDisplayDoesNotPromoteCollaboratorsOrPublisherToInitiator] : XCTAssertEqual failed: ("TopicDetail(publisherAuthoritySource: nil, categoryNames: [], id: 7, name: "Synthetic route", introduction: nil, subtitle: nil, imageURL: nil, images: [], clubName: Optional("Synthetic club"), averageRating: nil, totalTimeSeconds: 
Tests/CoreTests/UGCContentSafetyServiceTests.swift:292: error: -[QuestifyCoreTests.UGCContentSafetyServiceTests testFormReportsSendTheLabelAndCommunityReportsSendTheDetailText] : XCTAssertEqual failed: ("Optional("/api/v1/community/reports")") is not equal to ("Optional("/api/community-trust/reports/submit")")
Tests/CoreTests/WP08HostTipSurfaceTests.swift:41: error: -[QuestifyCoreTests.WP08HostTipSurfaceTests testGrantCoversTheNamedRoutesAndLeavesMoneyClosed] : XCTAssertFalse failed - /api/coupon/usability
Tests/CoreTests/ZzZzCov4AccountPublishPinTests.swift:191: error: -[QuestifyCoreTests.ZzZzCov4AccountPublishPinTests testQuoteCreatePayRefundPayoutWithdrawalAndPricingConfirmSendNothing] : XCTAssertFalse failed
Tests/CoreTests/ZzZzCov4AccountPublishPinTests.swift:203: error: -[QuestifyCoreTests.ZzZzCov4AccountPublishPinTests testQuoteCreatePayRefundPayoutWithdrawalAndPricingConfirmSendNothing] : XCTAssertThrowsError failed: did not throw an error
Tests/CoreTests/ZzZzZzCov4ClubContractPinTests.swift:272: error: -[QuestifyCoreTests.ZzZzZzCov4ClubContractPinTests testPayRefundPayoutWithdrawalPaidOrdersQuoteCreateAndPricingConfirmSendNothing] : XCTAssertFalse failed
Tests/CoreTests/ZzZzZzCov4ClubContractPinTests.swift:286: error: -[QuestifyCoreTests.ZzZzZzCov4ClubContractPinTests testPayRefundPayoutWithdrawalPaidOrdersQuoteCreateAndPricingConfirmSendNothing] : XCTAssertThrowsError failed: did not throw an error
```

## Fixed by the coordinator (04:09 UTC, verified on the Mac): skip these
- PlayReadCapabilityTests.testServerSpectatorMarkerDoesNotGrantRegistrationOrCompletion: test updated to the MP lead-spectator rule; the answer block is still asserted.
- ProfileContractTests.testOrderDetailFactsFollowTheMiniProgramCard: **bug fixed**, 金额待确认 shows only on the current refund stage's row (`Core/ProfileContracts.swift`).
- ProfileContractTests.testOrderTeamStartedFollowsTheMiniProgramStartTime: the fixture date had passed (time bomb); moved to 2099.
- PlayToolsSessionStatsTests.testElapsedFallsBackToStartedAtWithoutTheBoard: **bug fixed**, restored the MP `scoreScreen` elapsed fallback lost in the A/B merge (`Core/PlayToolsSessionStats.swift`).
- ReleaseMoneyWriteSwitchDerivationTests.testReleaseBuildKeepsCompileTimeConstants: test typo (`.{name}` was missing the `\` for interpolation); code correct.
- PayoutReceiverClientTests.testChinaProductionRefusesEveryPayoutRouteUntilTheSwitchOpens: `settlement/mine` is a read since d91183eb8 (r8 CLB-settlement-05); excluded like settlementSummary.
- OwnerDecisionGuardTests.testOWND05c…: assertion fixed; the same test sends an unbind earlier, so "nothing new sent" means count stays 1.

## Notes for core-green on the rest
- PrivacyProtectionPageModelTests (3): `/api/compliance/usage-records` became liveInProduction in 5f15cb741. Decide whether that was deliberate (then the page shows history and `usageRecordHistoryHidden` should follow) or a mistake (then remove it from the production grant). Don't just flip the test.
- ZzZz*Cov4*PinTests, WP08HostTipSurface, ChinaReviewedRouteCapability hidden routes, OfflineRetry money write, StripePay USD quote: check whether a money/route grant was widened on purpose (owner 11-26 'money on' allowed payment/refund in Release via the host derivation) versus by accident. Safety rule: money writes must still be refused when the switch is off.
- UGCContentSafetyServiceTests.testFormReportsSend…: **bug fixed** (App Review 1.2): member/activity/merchant/rating reports went to v1/community/reports, which 404s them on the deployed backend; they now use /api/community-trust/reports/submit (`Core/UGCContentSafetyService.swift`).
- OPTTriageClosureTests.testCartCallSiteAbsenceCitesOWNOPT011: line-number pins replaced by file + content checks (they broke on every edit).
- ReadCoalescingPassTests.testOverlapping…: test race (one yield did not let the 2nd call join under load); coalescing code is correct.
- RoamOfficialTasksTests.testUnavailableOrUnsignedSceneNeverReads: guests read 全部 since e696328d5 (D-73, MP); test asserts ["all"] for guests and still no reads without a roam identity.
- SearchMapTests.testCurrentAggregate401…: guests search clubs since 7d8d5e6db (MP club/list @Anonymous).
- **InboundLinkCatalogTests.testReviewedPagesOpenOrFallBack: FIXED by coordinator 04:27 (real bug, roam share links opened nothing; NativeNavigationCompletion now falls to MiniProgramPageLink for non-id queries). Original note:** `https://www.chengyinhub.com/subpackageRoam/session/index?shareToken=tok` routes to "no navigation" (shared footprint links don't open). `MiniProgramPageLink` rules allow `shareToken` and `opaqueShareToken("tok")` passes, so look at `AppUniversalLinkRouter.route` → `policy.parse(url)` for non-`/app` paths (since f494e030c / 85ef5205c). Fix the routing, not the test.
- TopicTests.testTopicDisplay…: the publisher line is contentPublisherName since 252af5c46 (MP); the test still asserts no collaborator or nickname becomes the initiator.
- MemberBenefitsLifetimeTests…: 8 benefit rows since 0f2697fea (MP buildBenefits, no 发布优惠券).
- ZzZzCov4AccountPublishPinTests / ZzZzZzCov4ClubContractPinTests: pricing confirm is not money since aac860d1c (R7-PC-B4-1); every money write (pay/refund/payout/withdraw/quote/create) still refuses with the switch off.
- WP08HostTipSurfaceTests: coupon usability is a WP-07 read (4a3fbac20); the host-tip grant still excludes it.
- ChinaReviewedRouteCapabilityTests.testHiddenRoutes…: public map-layer read admitted in d1092e29f; withdrawal/pay/cart/login stay hidden.
- OfflineRetryPackage63Tests…: **bug fixed**, the offline queue matched routes on the raw path, so production (`/prod-api/api/...`) money writes were refused only as 'not idempotent' and no production write ever matched its idempotency rule. It now matches from the `/api/` segment (`Core/OfflineIdempotentWriteQueue.swift`).
- StripePayContractsTests.testUSDQuote…: fixture sent payAmount as a string; the backend's RegistrationQuoteResult.payAmount is BigDecimal (JSON number) and the app rightly refuses string money. Fixture fixed.
- PrivacyProtectionPageModelTests (3): usage-records is live since 5f15cb741, so the history shows ('—' unknown, '0' literal zero); money switches still asserted off.

## 2026-11-29 11:45 UTC: full Core suite green
`swift_package_test` on `ui/combined-r7` 6c9ac7e80: **19191 passed, 0 failed, 2 skipped** (PlayRecoveryH4 skips are intentional).
Real bugs fixed on the way: public template info/list reads always refused (CRLF is one Swift Character, 23a74dae2);
scoped (`scope=MERCHANT`) shelf pages refused by the wire builder; medal image shown without a valid medal name.
Decisions: free-mode GPS arrival only on story-locked cards (MP fe-story-visit lock-card button), usage-records stays live (5f15cb741).
Lane rule: run the Core tests you touch before pushing; a Core test that does not compile blocks the whole suite (K60 missing `try` twice today).
