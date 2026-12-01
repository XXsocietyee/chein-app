# k60-contracts-d (round 3): API contract tests, Core only, paths p–z

Lane `k60-contracts-d`, branch `mp/r3-k60-contracts-d` (from `origin/ui/combined-r7`). Wave K60-B, shared with `k60-contracts` (a–f) and `k60-contracts-c` (g–o). **Slice: every `/api/` path whose first segment after `/api/` (or `/api/v1/`) starts with p–z.** Only Core tests change; app screens are not touched.

**How paths are enumerated.** Every `"api/..."` / `"/api/..."` literal in `Core/` is listed (`api/v1/` folded into `api/`), filtered to first segment p–z, and compared with the literals in `Tests/CoreTests/`. On `ui/combined-r7` @ `b2bb11999` there were 481 distinct p–z literals; 62 concrete paths had no literal in any Core test. Those go first. Many of them appear only in the route catalogs (`ChinaReviewedRouteCapability`, `RePoint10Routes`) and have no Core sender; they are listed under "Catalog only" below and get a catalog pin in a later run.

**Rule for "pinned".** One test function names the literal path, asserts the HTTP method, pins the query or body parameter names, and decodes a realistic fixture with the app's real model type through the real Core service and a recording transport. Rows marked *request shape only* are reward or money writes behind release switches: the test builds the request with the real Core builder and nothing is sent.

**Rules kept.** No switch changed. Fixtures have no secrets (hosts `*.test`, dummy tokens; the US Apple values are the existing synthetic `USAppleFixtures`). Nothing deployed; `main` untouched. No Swift compiler in the cloud: argument labels were checked by hand against the Core declarations, and the four Swift traps from the 11-29 03:10 compile check were obeyed (no `await` inside `XCTAssert…`/`XCTUnwrap`, no `hash`/`description`/`name` properties, `OperationEndpointApproval.init` called with `try`, no `[Any]` equality).

## Slice 1 (11-29): play, team pool, user, US auth, roam, reward pledge, 23 paths

| path | method / params | test | status |
|---|---|---|---|
| `/api/play/environment` | GET `topicId` | `K60PlayContractTests.testEnvironmentIsGetWithTopicIDAndDecodesWeatherAndEvents` | pinned |
| `/api/play/companionLine` | GET `topicId` (or `activityId`) | `K60PlayContractTests.testCompanionLineIsGetWithScopeFieldAndDecodesTrimmedLine` | pinned |
| `/api/play/egg/collect` | POST multipart `eggId, content, topicId` | `K60PlayContractTests.testEggCollectIsMultipartPostWithEggContentAndTopic` | pinned (envelope-only reply, nothing to decode) |
| `/api/play/orient/session` | GET `sessionId` | `K60PlayContractTests.testOrientSessionIsGetWithSessionIDAndDecodesRunningPhase` | pinned |
| `/api/team/pool` | GET `teamId` | `K60TeamPoolContractTests.testPoolIsGetWithTeamIDAndDecodesBudgetTimerAndScore` | pinned |
| `/api/team/pool/hint` | POST JSON `teamId, nodeId, requestId` | `K60TeamPoolContractTests.testHintIsJSONPostWithTeamNodeRequestIDAndDecodesHint` | pinned |
| `/api/team/pool/skip` | POST JSON `teamId, nodeId, requestId` | `K60TeamPoolContractTests.testSkipIsJSONPostWithTeamNodeRequestIDAndDecodesCoveredReplay` | pinned |
| `/api/team/pool/timer/start` | POST JSON `teamId, requestId` | `K60TeamPoolContractTests.testTimerStartIsJSONPostWithTeamAndRequestIDAndDecodesPool` | pinned |
| `/api/team/pool/requests/{requestId}` | GET `teamId` | `K60TeamPoolContractTests.testRequestReceiptIsGetWithTeamIDAndDecodesAppliedResult` | pinned |
| `/api/user/follow-list` | GET `kind, cursor, limit` | `K60UserContractTests.testFollowListIsGetWithKindCursorLimitAndDecodesRows` | pinned |
| `/api/user/address/setDefault` | POST multipart `id, isDefault` | `K60UserContractTests.testAddressSetDefaultIsMultipartPostWithIDAndIsDefault` | pinned (envelope-only reply) |
| `/api/us/auth/apple/challenges` | POST JSON `{}` | `K60USAuthContractTests.testAppleChallengeIsPostWithEmptyObjectAndDecodesChallenge` | pinned (DEBUG offline seam; production gate stays off) |
| `/api/us/auth/apple/exchange` | POST JSON `challengeId, state, identityToken` | `K60USAuthContractTests.testAppleExchangeIsPostWithChallengeStateTokenAndDecodesAccount` | pinned (DEBUG offline seam) |
| `/api/us/auth/session` | GET, Bearer, no query | `K60USAuthContractTests.testSessionIsBearerGetWithoutQueryAndDecodesRealmAccount` | pinned (DEBUG offline seam) |
| `/api/roam/badge/shop-streak` | GET (no query) | `K60RoamContractTests.testShopStreakBadgeIsGetWithoutQueryAndDecodesBadge` | pinned |
| `/api/personal-exploration-export/prepare` | POST JSON `startDate, endDateExclusive, pageSize` | `K60RoamContractTests.testExportPrepareIsJSONPostWithRangeAndPageSizeAndDecodesSnapshot` | pinned |
| `/api/personal-exploration-export/page` | POST JSON `cursor` | `K60RoamContractTests.testExportPageIsJSONPostWithCursorAndDecodesRecords` | pinned |
| `/api/rewards/noncash/claims` | POST JSON `requestId, versionId, branch, subjectId` | `K60RewardPledgeContractTests.testNoncashClaimIsJSONPostWithRequestVersionBranchSubject` | request shape only |
| `/api/rewards/noncash/claims/recover` | POST JSON `requestId` (original id only) | `K60RewardPledgeContractTests.testNoncashClaimRecoverIsJSONPostWithOriginalRequestIDOnly` | request shape only |
| `/api/rewards/noncash/cases` | POST JSON `awardId, versionId, reason` (`CASH_REFUND` refused) | `K60RewardPledgeContractTests.testNoncashCaseOpenIsJSONPostWithAwardVersionReasonAndNeverCash` | request shape only |
| `/api/reward-pledge/fulfilment/expire` | POST JSON `awardId` | `K60RewardPledgeContractTests.testFulfilmentExpireIsJSONPostWithAwardIDOnly` | request shape only |
| `/api/reward-pledge/pledges` | GET (no query) | `K60RewardPledgeContractTests.testOwnedPledgesIsGetWithoutQueryOrBody` | request shape only (merchant read; no player decoder) |
| `/api/reward-pledge/review` | GET (no query) | `K60RewardPledgeContractTests.testReviewQueueIsGetWithoutQueryOrBody` | request shape only (review read; no player decoder) |

No Core model change was needed in this slice: every field the fixtures carry was already decoded.

## Slice 2 (11-29): reward-pledge fulfilment + lifecycle, noncash reads, topic cover selection, 21 paths

| path | method / params | test | status |
|---|---|---|---|
| `/api/reward-pledge/fulfilment/preview` | POST JSON `awardId` | `K60RewardPledgeContractTests.testFulfilmentPreviewIsJSONPostWithAwardIDOnly` | request shape only |
| `/api/reward-pledge/fulfilment/redeem` | POST JSON `awardId, confirm` | `K60RewardPledgeContractTests.testFulfilmentRedeemIsJSONPostWithAwardIDAndExplicitConfirm` | request shape only |
| `/api/reward-pledge/fulfilment/awards` | GET (no query) | `K60RewardPledgeContractTests.testFulfilmentStoreAwardsIsBareGetAndDecodesAwardRows` | pinned (request shape + `RewardPledgeAwardRow.decodeList`) |
| `/api/reward-pledge/fulfilment/resolve` | POST JSON `code` (trimmed) | `K60RewardPledgeContractTests.testFulfilmentResolveIsJSONPostWithTrimmedCodeOnly` | request shape only |
| `/api/reward-pledge/ops/{op}/{key}` | GET, op in draft/submit/confirm/hold/withdraw/expire/return | `K60RewardPledgeContractTests.testOpsReceiptIsBareGetWithOpAndKeyInPath` | request shape only |
| `/api/reward-pledge/{pledgeId}/submit` | POST, no body | `K60RewardPledgeContractTests.testPledgeSubmitIsBarePostWithPledgeIDInPath` | request shape only |
| `/api/reward-pledge/{pledgeId}/confirm` | POST, no body | `K60RewardPledgeContractTests.testPledgeConfirmIsBarePostWithPledgeIDInPath` | request shape only |
| `/api/reward-pledge/{pledgeId}` | GET (no query) | `K60RewardPledgeContractTests.testPledgeReadIsBareGetWithPledgeIDInPath` | request shape only |
| `/api/reward-pledge/{pledgeId}/freeze` | POST JSON `ruleVersion` | `K60RewardPledgeContractTests.testPledgeFreezeIsJSONPostWithRuleVersionOnly` | request shape only |
| `/api/reward-pledge/{pledgeId}/stats` | GET (no query) | `K60RewardPledgeContractTests.testPledgeStatsIsBareGetWithPledgeIDInPath` | request shape only |
| `/api/reward-pledge/versions/{versionId}/hold` | POST, no body | `K60RewardPledgeContractTests.testVersionHoldIsBarePostWithVersionIDInPath` | request shape only |
| `/api/reward-pledge/versions/{versionId}/withdraw` | POST, no body | `K60RewardPledgeContractTests.testVersionWithdrawIsBarePostWithVersionIDInPath` | request shape only |
| `/api/reward-pledge/awards/{awardId}/return-to-pool` | POST, no body | `K60RewardPledgeContractTests.testAwardReturnToPoolIsBarePostWithAwardIDInPath` | request shape only |
| `/api/reward-pledge/review/{versionId}` | GET (no query) | `K60RewardPledgeContractTests.testReviewVersionIsBareGetWithVersionIDInPath` | request shape only |
| `/api/rewards/noncash/cases/{caseId}` | GET (no query) | `K60RewardPledgeContractTests.testNoncashCaseReadIsBareGetWithCaseIDInPath` | request shape only |
| `/api/rewards/noncash` | GET (no query) | `K60RewardPledgeContractTests.testNoncashListIsBareGetAndDecodesAwardRows` | pinned (request shape + `RewardPledgeAwardRow.decodeList`) |
| `/api/rewards/noncash/{awardId}` | GET (no query; `/` refused) | `K60RewardPledgeContractTests.testNoncashDetailIsBareGetWithAwardIDInPath` | request shape only |
| `/api/rewards/noncash/versions/{versionId}` | GET `branch=THEME, subjectId` | `K60RewardPledgeContractTests.testNoncashOfferIsGetWithBranchAndSubjectQuery` | request shape only |
| `/api/rewards/noncash/subjects/{subjectId}` | GET (no query) | `K60RewardPledgeContractTests.testNoncashSubjectCatalogIsBareGetWithSubjectIDInPath` | request shape only |
| `/api/topic/cover/selection` | POST JSON `topicId, expectedConfigVersion, expectedSelectionVersion, expectedContentSlotId, requestId, assetId, sourceVersion, contentHash` | `K60TopicCoverContractTests.testSelectionIsJSONPostWithCASFieldsAndDecodesReceipt` | pinned (author-only approval seam) |
| `/api/topic/cover/selection/status` | POST JSON, same 8 fields | `K60TopicCoverContractTests.testSelectionStatusIsJSONPostWithSameCASFieldsAndDecodesReceipt` | pinned (author-only approval seam) |

No Core model change: `RewardPledgeAwardRow` already decodes every award field (including numeric `historyId`), and the cover receipt decoder is exact-key. `api/reward-pledge/drafts` is left for the next run (needs a `CouponDefinition` fixture).

## Slice 3 (11-29): workshop owned package, paid installed text, paid professional targets/operations, owned list/detail, reward-pledge drafts, 11 paths

| path | method / params | test | status |
|---|---|---|---|
| `/api/workshop/owned/package` | POST form `claim_id` (no query, `no-store`) | `K60WorkshopContractTests.testOwnedPackageIsFormPostWithClaimIDAndDecodesFrozenTerms` | pinned (separate read approval; decodes `claimId, checkedAt, availability, packageInfo{versionLabel, validUntil, termsVersion, commercialUse, adaptation, translation, allowedRegions, theme/merchant/runLimit, requiredBindingCount}`) |
| `/api/workshop/owned/list` | POST form, empty body (no query) | `K60WorkshopContractTests.testOwnedListIsFormPostWithEmptyBodyAndDecodesClaims` | pinned (decodes `availability, hasMore`, item `claimId, acquiredAt, validUntil, storedStatus, status, publicationStatus`) |
| `/api/workshop/owned/detail` | POST form `claim_id` | `K60WorkshopContractTests.testOwnedDetailIsFormPostWithClaimIDAndDecodesItem` | pinned (decodes `checkedAt`, item incl. `publicationStatus=RETIRED`) |
| `/api/workshop/v2/purchased/installed-text/detail` | POST form `license_id, request_id` | `K60WorkshopContractTests.testInstalledTextDetailIsFormPostWithLicenseAndRequestIDAndDecodesMemberText` | pinned (body-read approval; decodes member text `title, questionName, questionAnswer, hint1, hint2, answerReveal` bound to the install receipt) |
| `/api/workshop/purchased/professional-targets/list` | POST JSON `licenseId, beforeTopicId` | `K60WorkshopContractTests.testProfessionalTargetsListIsJSONPostWithLicenseAndDecodesTargets` | pinned (decodes `topicId, name, productType, routeConfigVersion, mode, ownerModeFingerprint`, page `hasMore/nextBeforeTopicId`) |
| `/api/workshop/purchased/professional-targets/detail` | POST JSON `licenseId, topicId` | `K60WorkshopContractTests.testProfessionalTargetDetailIsJSONPostWithLicenseAndTopicAndDecodesTarget` | pinned |
| `/api/workshop/purchased/professional-operations/status` | POST JSON `requestId` | `K60WorkshopContractTests.testProfessionalOperationStatusIsJSONPostWithRequestIDOnlyAndDecodesCreation` | pinned (decodes `state, safeToReplace, commandHash, createdAt, rejectionCode, creation{templateId, targetTopicId, state}`) |
| `/api/workshop/purchased/professional-operations/history` | POST JSON `licenseId, beforeOperationKey` | `K60WorkshopContractTests.testProfessionalOperationHistoryIsJSONPostWithLicenseAndCursorAndDecodesReferences` | pinned (decodes `operationKey, commandHash, command`, `scannedCount`) |
| `/api/workshop/purchased/professional-operations/submit` | POST JSON, the 15 command fields (`schema … confirmedMode`), via the mutation transport only | `K60WorkshopContractTests.testProfessionalOperationSubmitIsJSONPostWithFullCommandThroughMutationTransport` | pinned (write approval + one-shot confirmation; recording transport, nothing sent) |
| `/api/workshop/purchased/professional-operations/cancel` | POST JSON, same command body | `K60WorkshopContractTests.testProfessionalOperationCancelIsJSONPostWithSameCommandAndDecodesCancelled` | pinned (recording transport) |
| `/api/reward-pledge/drafts` | POST JSON `requestId, couponId, supplyRef, terms, quantity, serviceStart, serviceEnd, redeemStart, redeemEnd, rewardKind=NON_CASH` | `K60RewardPledgeContractTests.testPledgeDraftIsJSONPostWithCouponSupplyAndWindowFromCoupon` | request shape only (merchant pledge write; window copied from the coupon) |

No Core model change: the workshop decoders are exact-key and already keep every field these fixtures carry (the MP has no workshop page; specs come from the Core contracts). Fixtures reuse the module's synthetic `WorkshopPackageTestData`, `WorkshopPaidTextFixture` and `WorkshopProfessionalFixture`.

## Slice 4 (11-29): workshop v2 purchased + install, creator pending-packages + public-theme-use, video bounty, 20 paths

| path | method / params | test | status |
|---|---|---|---|
| `/api/workshop/v2/purchased/list` | POST form, empty body or `before_order_line_id` (no query, `no-store`) | `K60WorkshopContractTests.testPurchasedV2ListIsFormPostWithOptionalCursorAndDecodesLicenseTerms` | pinned (decodes `checkedAt, hasMore, nextBeforeOrderLineId`, item `licenseId, moduleId, purchasedVersionId, acquiredAt, termsVersion, status, commercialUse, adaptation, translation, allowedRegions, theme/merchant/runLimit`) |
| `/api/workshop/v2/purchased/detail` | POST form `license_id` | `K60WorkshopContractTests.testPurchasedV2DetailIsFormPostWithLicenseIDAndDecodesItem` | pinned (decodes `contentHash, termsHash`; bare license keeps `checkedAt` as em dash) |
| `/api/workshop/v2/purchased/install/targets` | POST form `license_id, before_draft_id` | `K60WorkshopContractTests.testInstallTargetsIsFormPostWithLicenseAndDraftCursorAndDecodesMemberTemplates` | pinned (decodes `targetDraftId, targetRevision, businessType, targetPayloadHash, title`) |
| `/api/workshop/v2/purchased/install/history` | POST form `license_id, before_command_key` | `K60WorkshopContractTests.testInstallHistoryIsFormPostWithLicenseAndCommandCursorAndDecodesOutcomes` | pinned (decodes outcome `requestId, state, ownedDraftId, installedAt, holdDeadline`, command `planningRegion, targetDraftId`) |
| `/api/workshop/v2/purchased/install/status` | POST form `request_id` only | `K60WorkshopContractTests.testInstallStatusIsFormPostWithRequestIDOnlyAndDecodesReservedHold` | pinned (RESERVED: no draft id, no installedAt) |
| `/api/workshop/v2/purchased/install/submit` | POST JSON, 13 command fields (`schema … commercialUse`), mutation seam only | `K60WorkshopContractTests.testInstallSubmitIsJSONPostWithFullCommandThroughMutationTransport` | pinned (one-shot confirmation; recording transport, nothing sent) |
| `/api/workshop/creator/pending-packages/author` | POST JSON, 21 command fields (`requestId … acquisition`), mutation seam only | `K60WorkshopCreatorContractTests.testPendingAuthorIsJSONPostWithTwentyOneCommandFieldsThroughMutationSeam` | pinned (decodes metadata `targetId, revision, sourceTemplateId, moduleId, termsVersion, createdAt`; proposal only, no listing) |
| `/api/workshop/creator/pending-packages/list` | POST JSON `sourceTemplateId` (+ optional `afterTargetId`) | `K60WorkshopCreatorContractTests.testPendingListIsJSONPostWithSourceTemplateAndCursorAndDecodesProposals` | pinned (decodes `hasMore, nextCursor`, item `versionId, offerVersion`, expiry window) |
| `/api/workshop/creator/pending-packages/detail` | POST JSON `sourceTemplateId, targetId, expectedRevision` | `K60WorkshopCreatorContractTests.testPendingDetailIsJSONPostWithTargetAndRevisionAndDecodesOfferTerms` | pinned (decodes `termsDocument, omittedPlanningMetadata, textFields, proposedOffer.seller`) |
| `/api/workshop/creator/public-theme-use/preview` | POST JSON `sourceTemplateId` only | `K60WorkshopCreatorContractTests.testConsentPreviewIsJSONPostWithSourceTemplateIDOnlyAndDecodesPackageText` | pinned (decodes `templateHash, disclosureVersion, omittedPlanningMetadata`, text fields incl. `merchantGuide, questionAnswer`) |
| `/api/workshop/creator/public-theme-use/status` | POST JSON `requestId` only | `K60WorkshopCreatorContractTests.testConsentStatusIsJSONPostWithRequestIDOnlyAndDecodesRecordedReceipt` | pinned (decodes receipt `offerVersion, termsVersion, declaredAt, consentReference{scope, creatorMemberId, moduleId}`) |
| `/api/workshop/creator/public-theme-use/declare` | POST JSON, 13 fields incl. the 3 acknowledgements, mutation seam only | `K60WorkshopCreatorContractTests.testConsentDeclareIsJSONPostWithThirteenFieldsAndThreeAcknowledgementsThroughMutationSeam` | pinned (recording transport, nothing sent) |
| `/api/video-bounty/submission/mine` | GET, no query | `K60VideoBountyContractTests.testSubmissionMineIsBareGetAndProjectsMPRowFields` | pinned (MP row: platform→title, `status, url, window` "统计至" day, `note` only when REJECTED, `canAppeal, canCancel`) |
| `/api/video-bounty/accrual/mine` | GET, no query | `K60VideoBountyContractTests.testAccrualMineIsBareGetAndProjectsAmountViewsAndGroupViews` | pinned (MP row `amount, views, groupViews`; record only, no payout) |
| `/api/video-bounty/campaign/list` | GET, no query | `K60VideoBountyContractTests.testCampaignListIsBareGetAndProjectsKeyTitleDescriptionWindow` | pinned |
| `/api/video-bounty/submission/{id}/attribution` | GET, no query | `K60VideoBountyContractTests.testSubmissionAttributionIsBareGetWithIDInPathAndShowsBoundCounts` | pinned (BOUND + confirmed shows counts and amounts) |
| `/api/video-bounty/campaign/{id}/attribution` | GET `topicId` | `K60VideoBountyContractTests.testCampaignAttributionIsGetWithTopicIDQueryAndKeepsUnconfirmedCountsAsDash` | pinned (unconfirmed: em dash, never 0) |
| `/api/video-bounty/submission` | POST JSON `campaignKey, topicId, platform, sourceUrl, originGroupKey, requestId` | `K60VideoBountyContractTests.testSubmissionIsJSONPostWithCampaignTopicPlatformURLGroupAndRequestID` | pinned (trimmed URL, blank group → null, saved `vbsub-` request id) |
| `/api/video-bounty/submission/{id}/appeal` | POST JSON `note, requestId` | `K60VideoBountyContractTests.testAppealIsJSONPostWithTrimmedNoteAndRequestIDOnly` | pinned |
| `/api/video-bounty/submission/{id}/cancel` | POST JSON `requestId` only | `K60VideoBountyContractTests.testCancelIsJSONPostWithRequestIDOnly` | pinned |

No Core model change: the workshop and creator decoders are exact-key and keep every field these fixtures carry. The MP video-bounty view (`subpackageA/utils/video-bounty-view.js`) derives `title` from the platform, which `VideoBountySubmissionFact.platform` keeps, so nothing the MP page shows is dropped. Fixtures reuse the module's synthetic `WorkshopPurchasedTestData`, `WorkshopCreatorPendingCoreTests` and `WorkshopCreatorConsentTests` data.

## Slice 5 (11-29): gameplay presets and official routes, 5 paths

| path | method / params | test | status |
|---|---|---|---|
| `/api/preset/gameplay/list` | GET, no query | `K60PresetContractTests.testGameplayListIsBareGetAndDecodesCatalogAndRequiredFields` | pinned (decodes `catalogVersion`, preset `presetKey, version, sourceMark, title, purpose, category, authorTodos, templateSource, requiredFields{key, kind, label, maxLength, min, max}`) |
| `/api/preset/gameplay/info` | GET `presetKey` | `K60PresetContractTests.testGameplayInfoIsGetWithPresetKeyAndDecodesWrappedPreset` | pinned (wrapped `preset`, field `name` fallback, `items`) |
| `/api/preset/gameplay/draft` | POST JSON `requestId, presetKey, inputs` | `K60PresetContractTests.testGameplayDraftIsJSONPostWithRequestPresetInputsAndDecodesReceipt` (+ `testGameplayDraftWithMoneyKeyIsNotSent`) | pinned (decodes `draftId, writeReceipt.state, authorTodos`; a money key is refused before sending) |
| `/api/preset/route/list` | GET, no query | `K60PresetContractTests.testOfficialRouteListIsBareGetAndDecodesMPRowFields` | pinned (MP `official-routes` row `id, name, cover, metaText` = city · km · duration; nameless rows dropped) |
| `/api/preset/route/info` | GET `id` | `K60PresetContractTests.testOfficialRouteInfoIsGetWithIDAndDecodesOrderedNodes` | pinned (MP `official-route` node `order, name, address, stayText, img`, lat/lng only when both present) |

No Core model change: every field the two MP route pages show is decoded.

## Slice 6 (11-29): publish home, publisher identity, products and points, 7 paths

| path | method / params | test | status |
|---|---|---|---|
| `/api/publish/home` | POST JSON `{}` (empty body, no query) | `K60PublishContractTests.testPublishHomeIsEmptyJSONPostAndDecodesRoleQuotaAndPermission` | pinned (decodes `role, quota.themesRemaining, permission.canSimplePublish, permission.canProPublish`) |
| `/api/publisher/identity/status` | POST JSON `{}` (empty body, no query) | `K60PublishContractTests.testIdentityStatusIsEmptyJSONPostAndDecodesRegisteredBoolean` | pinned (decodes `registered`) |
| `/api/publisher/identity/status` | POST JSON `{}` (registration-service sender) | `K60PublishContractTests.testIdentityStatusThroughRegistrationServiceDecodesFalse` | pinned (decodes `registered`) |
| `/api/publisher/identity` | POST JSON `realName, idCard, consent, source` | `K60PublishContractTests.testIdentityRegisterIsJSONPostWithFourFieldsAfterStatusPreflight` | pinned (write: request shape only; status preflight first) |
| `/api/product/list` | POST multipart `sort_type, keyword` (`merchant_id` when given) | `K60ProductPointsContractTests.testProductListIsMultipartPostWithSortTypeKeywordAndDecodesTable` | pinned (decodes `rows[].id, productName, price, originalPrice, stock, unit, pic; total`) |
| `/api/product/list` | POST multipart `sort_type` (default) | `K60ProductPointsContractTests.testProductListDefaultSendsOnlySortType` | pinned (decodes `rows, total`) |
| `/api/product/info` | POST multipart `id` | `K60ProductPointsContractTests.testProductInfoIsMultipartPostWithIDAndDecodesSkuList` | pinned (decodes `id, productName, price, originalPrice, albumPics, detailHtml, skuList[].id, skuName, price, stock`) |
| `/api/points/list` | POST multipart (no fields) | `K60ProductPointsContractTests.testPointsListIsEmptyMultipartPostAndDecodesBareLedgerRows` | pinned (decodes `id, currentPoints, changePoints, afterPoints, changeType, eventType, eventId, changeReason, createTime`) |
| `/api/points/list` | POST urlencoded (empty body; `MemberRound2Service`, no App caller) | `K60ProductPointsContractTests.testMemberRoundTwoPointsListIsEmptyURLEncodedPost` | pinned (request shape; reply `.ok`) |
| `/api/points/result_list` | POST multipart (no fields) | `K60ProductPointsContractTests.testPointsResultListIsEmptyMultipartPostAndDecodesListedRules` | pinned (decodes `id, eventType, title, description, value, pointsNum, status, delFlag`) |

No Core model change: the MP points-history row (`reason, timeText, deltaText, afterText`) maps to `changeReason, createTime, changePoints, afterPoints`, all decoded. Extra senders not pinned: `ProjectEditHTTPService.preflight` (publish home), `PublishingAuxiliaryService.identityAlreadyRegistered` and `MerchantOnboardingService` (identity).

## Slice 7 (11-29): public catalog, rank, role, unified search, club stats, 10 paths

| path | method / params | test | status |
|---|---|---|---|
| `/api/public-catalog/city/list` | POST form (empty body) | `K60PublicCatalogContractTests.testCityListIsEmptyFormPostAndDecodesCities` | pinned (decodes `cityCode, cityName`) |
| `/api/public-catalog/filters` | POST form `locale` | `K60PublicCatalogContractTests.testFiltersIsFormPostAndDecodesCityOptions` | pinned (decodes `cityCode, cityName`) |
| `/api/public-catalog/ids` | POST form `ids, locale` | `K60PublicCatalogContractTests.testIdsIsFormPostWithIdsAndDecodesCards` | pinned (decodes `id, name, priceState, priceFrom`) |
| `/api/public-catalog/info` | POST form `id, locale` | `K60PublicCatalogContractTests.testInfoIsFormPostWithIDAndDecodesEveryCardField` | pinned (decodes `id, canonicalPath, cityCode, cityName, name, subtitle, summary, imgUrl, productType, chapterNames, priceFrom, priceState, priceUnit, saleState, freeSelfPlay, groupEligible, schoolEligible, requestedLocale, actualLocale, translationState, revision.state`) |
| `/api/public-catalog/list` | POST JSON `locale, sort, product_type?, pageNum, pageSize` | `K60PublicCatalogContractTests.testLibraryListIsJSONPostWithPagingAndDecodesMPLibraryRow` | pinned, App sender `PlatformPass.publicLibrary` (decodes `id, name, imgUrl, productType, cityName, totalTime, passCovered`); second sender `PWaveReader.themeCatalog(.list)` form `city_code, locale, sort` pinned by `testReaderListIsFormPostAndDecodesCards` |
| `/api/public-catalog/map` | POST form `city_code` | `K60PublicCatalogContractTests.testMapIsFormPostWithCityCodeAndDecodesCityCards` | pinned (decodes `id, name, cityCode, cityName`) |
| `/api/rank/list` | GET `scope, scopeId, period` | `K60RankRoleSearchContractTests.testRankListIsGetWithScopeScopeIdPeriodAndDecodesScopedBoard` | pinned, App sender `JourneyLoopSource.rank` (decodes `scope, scopeId, period, periodStart, periodEnd, scoreBasis, entries[rank, memberId, nickname, avatar, score], me, coverage[rankedMembers, unverifiedRuns, unattributedRuns]`); other senders `PWaveReader` quest board, `PlayRoamRound2Service` |
| `/api/role/info` | POST, no body | `K60RankRoleSearchContractTests.testRoleInfoIsBodylessPostAndDecodesRoleClubsAndPermission` | pinned (decodes `role, isClubLeader, ownedClubs, permission.maxThemes, canPublishCoupon, canRedeemCoupon, canBranch, canGameMechanic, canOpenAsNode, canDesignMedal, canCreateGroup, withdrawable`) |
| `/api/search/unified` | GET `keyword, types, city_code, pageNum, pageSize` | `K60RankRoleSearchContractTests.testUnifiedSearchIsGetWithMPQueryAndDecodesTypedRows` | pinned, App sender `MapSearchPlayerService.unifiedSearch` (decodes `total, rows[type, id, name, title, addressName, topicId]`); second sender `PlayerContentRound2Service.searchUnified` (form POST) not pinned here |
| `/api/stats/club` | POST JSON `clubId` | `K60RankRoleSearchContractTests.testClubStatsIsJSONPostWithClubIdAfterAccessAndDecodesOverview` | pinned (decodes `clubId, topicCount, participants, completed, overallRate, topics[topicId, name, participants, completed, completionRate]`) |

No Core model change: the MP library row (`id, title, free, city, data, tags`) is fully decoded by `PlatformPassLibraryCard.catalog`.

## Slice 8 (11-29): channel progress, progress privacy and project paths, 10 paths

| path | method / params | test | status |
|---|---|---|---|
| `/api/progress/meter` | GET `activity_id, channel_id, subject_id, subject_type, topic_id` | `K60ChannelProgressContractTests.testMeterIsGetWithFiveMemberQueryFieldsAndDecodesMeter` | pinned (decodes `visible, subjectId, topicId, activityId, required, done, percent, completed, asOf, revision, visibility.aggregate/detail, currentNodeId, completedNodeIds`) |
| `/api/progress/requests/{id}` | GET (no query, no body) | `K60ChannelProgressContractTests.testRequestReceiptIsBareGetOnRequestIDPathAndDecodesAppliedReceipt`, `testRequestReceiptNotFoundIsNil` | pinned (decodes `requestId, status, replayed, revision, appliesTo`; 404 `PROGRESS_REQUEST_NOT_FOUND` -> nil) |
| `/api/progress/requests` | GET `request_id` | `K60ChannelProgressContractTests.testPrivacyReceiptIsGetWithRequestIDQueryAndDecodesChannelReceipt` | pinned via `NativeProgressPrivacyService.receipt` (decodes `actor_id, request_id, scope_type, scope_id, payload_hash, outcome, applied_revision`) |
| `/api/privacy/progress` (GET) | GET `channel_id` | `K60ChannelProgressContractTests.testChannelPrivacyReadIsGetWithChannelIDAndDecodesScopes`, `testChannelPrivacyReadWithoutChannelIsNotSent` | pinned via App sender `NativeChannelProgressService.privacy` (decodes `aggregate_scope (FRIEND->SELF), detail_scope, photo_scope, leaderboard_scope, revision, updated_at, verified_at, applies_to, effective`); other sender `NativeProgressPrivacyService` USER target, bare GET: `testUserPrivacyReadIsBareGetAndDecodesSettingsSnapshot` |
| `/api/privacy/progress` (POST) | POST JSON `aggregate_scope, detail_scope, photo_scope, leaderboard_scope, expected_revision, request_id` | `K60ChannelProgressContractTests.testChannelPrivacySaveIsJSONPostWithSnakeCaseCommandAndDecodesReceipt` | pinned request shape via App sender `NativeChannelProgressService.save` (decodes `request_id, status, replayed, revision`); other sender USER target JSON `request_id, aggregate_scope, expected_updated_at`: `testUserPrivacyWriteIsJSONPostWithAggregateOnlyBodyAndDecodesReceipt` |
| `/api/project/my` | POST multipart `type, state, ownerType, pageNum, pageSize` | `K60ProjectContractTests.testMyProjectsCreatorReadIsMultipartPostAndDecodesCardFields`, `testMyProjectsPublishingReadIsMultipartPostWithPageSizeAndDecodesRows` | pinned via `CreatorContentService.projects` + `PublishingService.read(.projects)` (decodes `id, bizType, title, cover, projectTypeText, state, stateText, publishStatus, signupCount(Fact), viewCount(Fact), clubId, acceptStatusText, startTime, endTime, addressName, latitude, longitude, pendingVerifyCount, total`); `MerchantService.projects`/`MerchantContentService .projects` add `scope=MERCHANT` (not re-pinned) |
| `/api/project/home` | POST JSON `topicId, scope` | `K60ProjectContractTests.testProjectHomeMerchantWorkspaceIsJSONPostWithTopicAndScopeAndDecodesHome`, `testProjectHomeCircleHostIsJSONPostWithEmptyScopeAndDecodesThemeFacts` | pinned via `MerchantContentService.load(.project)` (`scope=MERCHANT`; decodes `topic.name/city, host.recruit.nodeFilled/nodeTotal/pendingCount, host.players.paidCount, join.registration.addressName`) and `PlayerGapService.circleHostTopic` (`scope=""`; decodes `circleThemeCode, circleReviewedAt`) |
| `/api/project/players` | POST JSON `topicId, scope` | `K60ProjectContractTests.testProjectPlayersIsJSONPostWithTopicAndScopeAndDecodesSanitizedRoster` | pinned via `MerchantContentService.loadOrdinaryMerchantParticipants` (decodes `rows.name/ticketName/state/phone(withheld), summary.paidCount/arrivedCount/pendingCount/refundedCount, contactVisible, contactHint`) |
| `/api/project/state-requests/context` | POST JSON `kind, resourceId` | `K60ProjectContractTests.testStateContextIsJSONPostWithKindAndResourceAndDecodesContext` | pinned via `PublishingService.prepareProject` (decodes `protocolVersion, kind, resourceId, title, online, baselineHash`) |
| `/api/project/state-requests/submit` | POST JSON `protocolVersion, requestId, payloadSHA256, payloadBase64Chunks` | `K60ProjectContractTests.testStateSubmitIsJSONPostWithChunkedOriginalCommandShape` | pinned request shape via `PublishingService.submit` journal seam (payload `originalPath, resourceId, baselineHash, expectedOnline, fields`; receipt `state, applied`) |
| `/api/project/state-requests/read` | POST JSON `protocolVersion, requestId, payloadSHA256, originalPath, resourceId, baselineHash, expectedOnline` | `K60ProjectContractTests.testStateReadIsJSONPostWithOriginalIdentityAndDecodesReceipt` | pinned via `PublishingService.readStateOutcome` (decodes `protocolVersion, requestId, originalPath, kind, resourceId, state, originalResult.applied`) |

No Core model change. `docs/mp-pages` lists these routes without field detail, so field pins follow the Core decoders and existing synthetic fixtures (`NativeChannelProgressFixtures`, `MerchantContentFixtureData`).

## Slice 9 (11-29): team, 22 paths

| path | method / params | test | status |
|---|---|---|---|
| `/api/team/my` | POST JSON `{}` | `K60TeamContractTests.testMyTeamsIsJSONPostWithEmptyObjectAndDecodesOwnedRows` | pinned (decodes `id/teamId, title, status, joinedCount, maxMembers, ownerType, ownerId, expireTime, joinMode, inviteCode` trimmed, `leaderMemberId`) |
| `/api/team/info` | POST JSON `teamId` or trimmed `inviteCode` | `K60TeamContractTests.testInfoIsJSONPostWithTeamIDOnlyAndDecodesTeamMembersAndViewerFacts`, `testInfoByInviteCodeSendsTrimmedCodeOnly` | pinned (team, `joined, leader`, members `memberId, memberName, role, avatar`) |
| `/api/team/kick` | POST JSON `memberId, teamId` | `K60TeamContractTests.testKickIsJSONPostWithMemberAndTeamID` | pinned (through `TeamCoordinator` + `TeamHTTPService` lease path) |
| `/api/team/quit` | POST JSON `teamId` | `K60TeamContractTests.testQuitIsJSONPostWithTeamIDOnly` | pinned |
| `/api/team/disband` | POST JSON `teamId` | `K60TeamContractTests.testDisbandIsJSONPostWithTeamIDOnly` | pinned |
| `/api/team/join` | POST JSON `inviteCode` (trimmed) | `K60TeamContractTests.testJoinIsJSONPostWithTrimmedInviteCodeOnly` | pinned (reply `data.id` → `postJoinDetailID`) |
| `/api/team/join-mode` | POST JSON `joinMode, teamId` | `K60TeamContractTests.testJoinModeIsJSONPostWithJoinModeAndTeamIDAndKeepsServerMode` | pinned (server `data.joinMode` kept) |
| `/api/team/create` | POST JSON `ownerType=2, ownerId, maxMembers` (+`joinMode=1` invite-only) | `K60TeamContractTests.testCreateContractCarriesOwnerTypeOwnerIDSizeAndOptionalJoinMode` | request shape only (`TeamWriteContract`; size outside 2…4 refused) |
| `/api/team/command` | POST JSON in MP order `<payload>, targetId, action, requestId` | `K60TeamContractTests.testCommandIsJSONPostInMPFieldOrderAndDecodesRejectedReceiptMessage` | pinned (receipt `state, errorCode, message`) |
| `/api/team/command/query` | POST JSON `requestId` only | `K60TeamContractTests.testCommandQueryIsJSONPostWithSavedRequestIDOnly` | pinned (UNKNOWN keeps id, APPLIED clears it) |
| `/api/team/command/cancel` | POST JSON original fields + `requestId` (sorted) | `K60TeamContractTests.testCommandCancelIsJSONPostWithOriginalFieldsPlusRequestID` | pinned (CANCELLED) |
| `/api/team/applications` | POST JSON `teamId` | `K60TeamContractTests.testApplicationsGapClientIsJSONPostWithTeamIDAndDecodesServerApplicantRow`, `testApplicationsGapClientStillDecodesLegacyApplicantKeys`, `testApplicationsNearbyReaderIsJSONPostWithTeamIDAndDecodesApplicant` | pinned; **Core fix** (see below) |
| `/api/team/handle` | POST JSON `approved, memberId, teamId` | `K60TeamContractTests.testHandleIsJSONPostWithApprovedMemberAndTeamID` | pinned (`AccountPublishRound4Client` + `NearbyTeamRequest` builder; the nearby adapter sends handle as `api/team/command action=handle`) |
| `/api/team/nearby` | GET `lat, lng, radius` | `K60TeamContractTests.testNearbyIsGetWithLatLngRadiusAndDecodesTeamCard` | pinned (decodes every MP nearby card field: leader, avatars, address, product, distance, counts, viewer status, ticket, expiry) |
| `/api/team/my-applications` | POST, no body | `K60TeamContractTests.testMyApplicationsIsBodylessPostAndDecodesStatusRows` | pinned (`teamId, title, leaderName, applyStatus, applyExpireTime, activityName, leaderAvatar, joinedCount, maxMembers`) |
| `/api/team/apply` | POST JSON `teamId` (+ trimmed `message`) | `K60TeamContractTests.testApplyIsJSONPostWithTeamIDAndDecodesServerExpiry` | pinned (`NearbyTeamHTTPWriteAdapter`; server `applyExpireTime` kept) |
| `/api/team/withdraw` | POST JSON `teamId` | `K60TeamContractTests.testWithdrawIsJSONPostWithTeamIDOnly` | request shape only (`NearbyTeamRequest.action`; adapter path covered by `NearbyTeamHTTPWriteTests`) |
| `/api/team/invite-qrcode` | POST JSON `teamId` | `K60TeamContractTests.testInviteQRCodeIsJSONPostWithTeamIDAndDecodesReadyImageAndCode` | pinned (READY → image + trimmed code; otherwise code only) |
| `/api/team/trail/state` | GET `activityId` | `K60TeamContractTests.testTrailStateIsGetWithActivityIDAndDecodesConsentFlags` | pinned (`available, share, decided`) |
| `/api/team/trail/consent` | POST JSON `activityId` (string), `share` | `K60TeamContractTests.testTrailConsentIsJSONPostWithStringActivityIDAndShare` | pinned |
| `/api/team/trail/sync` | POST JSON `activityId, pts, done` (+`finished`) | `K60TeamContractTests.testTrailSyncIsJSONPostWithPointsDoneAndDecodesTeams` | pinned (teams `key, name, avatar, done, pts`) |
| `/api/team/report` | POST JSON `reason` (trimmed), `teamId` | `K60TeamContractTests.testReportIsJSONPostWithTeamIDAndTrimmedReason` | pinned (`TeamOrientBoardHTTPAccess`) |

**Core fix (additive):** `TeamApplicantItem` (decoder behind `AccountPublishGapClient.teamApplications`) used synthesized keys `id, userID, nickname, avatarURL, message`, but the server row (the one `NearbyApplicant` reads and the MP team-detail applicant list shows) is `memberId, memberName, memberAvatar, applyMessage`, so a real reply failed to decode as a whole. It now reads the server keys first and still accepts the old keys; ids may be numbers or strings. The app's live applicant sheet maps `NearbyApplicant` and is unchanged.

## Slice 10 (11-29): user profile + address, account deregistration + SMS + session, user social + ledgers, welcome screen, 28 paths

| path | method / params | test | status |
|---|---|---|---|
| `/api/user/address/action` | POST multipart `fullName, mobilePhone, isDefault` + `requestId` (create) / `id, province, detailAddress` (edit) | `K60UserProfileContractTests.testAddressActionCreateIsMultipartPostWithFormFieldsRequestIDAndDecodesCreatedRow`, `testAddressActionEditKeepsIDAndHiddenAddressMetadataWithoutRequestID` | pinned (created row `id, fullName, mobilePhone, isDefault`; edit sends no `requestId`) |
| `/api/user/address/delete` | POST multipart `id` | `K60UserProfileContractTests.testAddressDeleteIsMultipartPostWithIDOnly` | pinned (envelope-only reply) |
| `/api/user/address/list` | POST, no body | `K60UserProfileContractTests.testAddressListIsBodylessPostAndDecodesRowsAndTotal` | pinned (`rows[id, fullName, mobilePhone, province, detailAddress, isDefault]`, `total`; int/string `isDefault`) |
| `/api/user/address/info` | POST multipart `id` | `K60UserProfileContractTests.testAddressInfoIsMultipartPostWithIDAndDecodesParticipant` | pinned |
| `/api/user/info` | POST form-urlencoded `member_id` | `K60UserProfileContractTests.testUserInfoIsFormPostWithMemberIDAndDecodesEditableProfile` | pinned (`nickname, introduction, avatar, wechat, casePics, caseIntroducton, sysCategoryList[id, categoryName]`, masked `phone`) |
| `/api/user/update` | POST JSON `name, introduction, avatar, wechat, casePics, tagIds` | `K60UserProfileContractTests.testUserUpdateIsJSONPostWithMPKeysAndKeepsPreservedFields` | pinned (unedited fields kept from the read; nickname trimmed) |
| `/api/user/nickname/check` | POST multipart `nickname` (normalized) | `K60UserProfileContractTests.testNicknameCheckIsMultipartPostWithNormalizedNicknameAndDecodesTaken` | pinned (`NICKNAME_TAKEN` → taken) |
| `/api/user/nickname/suggest` | POST multipart `baseName, cursor` | `K60UserProfileContractTests.testNicknameSuggestIsMultipartPostWithBaseNameCursorAndDecodesNextSuggestion` | pinned (`nickname`, next `cursor`) |
| `/api/user/profile/review` | GET, no query/body | `K60UserProfileContractTests.testProfileReviewIsBodylessGetWithoutQueryAndDecodesRejectedAvatar` | pinned (`available, currentVersion, avatar{versionNo, state, live}`) |
| `/api/user/deregister/status` | GET, no query/body | `K60AccountContractTests.testDeregisterStatusIsBodylessGetAndDecodesPendingDate` | pinned (`status, executeAfter, blockers`) |
| `/api/user/deregister/precheck` | POST form, no body | `K60AccountContractTests.testDeregisterPrecheckIsBodylessFormPostAndDecodesBlockersAndMethod` | pinned (`status, blockers, verificationMethod`) |
| `/api/user/deregister/apply` | POST form `requestId, smscode` | `K60AccountContractTests.testDeregisterApplyIsFormPostWithRequestIDAndSMSCodeAndDecodesPending` | pinned (PENDING + `executeAfter`; journal keeps the request id) |
| `/api/user/deregister/cancel` | POST, no body, between two status GETs | `K60AccountContractTests.testDeregisterCancelIsBodylessPostBetweenTwoStatusReads` | pinned (CANCELLED confirmed; cancel journal cleared) |
| `/api/user/deregister/result` | no sender | `K60AccountContractTests.testDeregisterResultStaysOutOfTheReviewedCatalogAndIsNeverOffered` | catalog pin (no mark; `offersResultRoute` false) |
| `/api/sms/send` | POST multipart `phone` (login, no auth); POST form `phone` (deregister) | `K60AccountContractTests.testSMSSendForLoginIsAnonymousMultipartPostWithPhoneOnly`, `testSMSSendForDeregisterIsFormPostWithBoundPhoneOnly` | pinned (envelope-only reply) |
| `/api/user/sms/send` | re-pointed → POST form `/api/sms/send` `phone` | `K60AccountContractTests.testUserSMSSendIsRepointedToProductionSMSSendFormWithPhoneOnly` | request shape only (`RePoint10Routes`; no transport sender) |
| `/api/userInfo` | POST, no body, `Authorization` | `K60AccountContractTests.testUserInfoIsBearerPostWithoutBodyAndDecodesAppUser` | pinned (`appUser` `userId, nickName, avatar, userType, role, point, levelId`) |
| `/api/user/setInviter` | POST multipart `inviter_id` | `K60AccountContractTests.testSetInviterIsMultipartPostWithInviterIDOnly` | pinned (envelope-only reply) |
| `/api/welcome-screen/get` | POST JSON `guild_id, guild_kind` | `K60AccountContractTests.testWelcomeScreenGetIsJSONPostWithGuildKindAndIDAndDecodesSignposts` | pinned (`viewer_id, guild_id, entry_channel_id, guild_kind, version, title, description`, signposts `channel_id, label, emoji`) |
| `/api/user/follow/action` | POST form `follow_member_id, follow` (1/0) | `K60UserSocialLedgerContractTests.testFollowActionIsFormPostWithFollowMemberIDAndFollowFlag` | pinned (`data.follow`, `msg`) |
| `/api/user/public-info` | POST multipart `member_id`, no token/cookies | `K60UserSocialLedgerContractTests.testPublicInfoIsMultipartPostWithMemberIDAndDecodesProfileHeader` | pinned (profile header, counts, `isFollow`, interests, `casePics`, join date, role) |
| `/api/user/invite_list` | POST multipart `pageNum, pageSize=100` | `K60UserSocialLedgerContractTests.testInviteListIsMultipartPostWithPageAndDecodesMembersAndRewardScan` | pinned (members `id, nickname, avatar, createTime`, total; reward scan via points list) |
| `/api/user/points/list` | POST multipart `pageNum, pageSize` | `K60UserSocialLedgerContractTests.testPointsListIsMultipartPostWithPageAndDecodesLedgerRows` | pinned (`currentPoints, changePoints, afterPoints, changeType, eventType, eventId, changeReason, createTime`) |
| `/api/user/points/statistics` | POST, no body | `K60UserSocialLedgerContractTests.testPointsStatisticsIsBodylessPostAndDecodesWeekRank` | pinned (`weekPoints, rankPercentage, totalUsers, userRank`) |
| `/api/user/balance/list` | POST multipart `pageNum, pageSize` (+`eventType`) | `K60UserSocialLedgerContractTests.testBalanceListIsMultipartPostWithPageAndEventTypeAndDecodesIncomeRows` | pinned (read only; `changeBalance, afterBalance, changeType, eventType, eventId, changeReason, createTime, currency`) |
| `/api/user/player-code` | POST JSON `{}` | `K60UserSocialLedgerContractTests.testPlayerCodeIsEmptyJSONPostAndDecodesHTTPSQRCodeOnly` | pinned (https `data.qr` only; `data:` URI refused) |
| `/api/user/list` | POST multipart `user_type=0` (+ trimmed `keyword`) | `K60UserSocialLedgerContractTests.testUserListIsMultipartPostWithUserTypeAndTrimmedKeywordAndDecodesCollaborators` | pinned (rows `id, nickname, followNum`) |
| `/api/ugc/block` | re-pointed → POST form `/api/im/block` `target_member_id` | `K60UserSocialLedgerContractTests.testUgcBlockIsRepointedToImBlockFormPostWithTargetMemberID` | catalog pin (no Core sender) |

`api/user/address` and `api/user/deregister` are catalog prefixes whose children are pinned above. No Core model change: every field the MP pages (`addressinfo`, `address`, `gerenziliao`, member pages) show was already decoded. Note for the owner of `AccountPublishLaneAContractTests.testCollaboratorListPinsPageNumPageSizeAndKeyword`: its name says `pageNum, pageSize`, but the real `api/user/list` builder sends only `user_type` and `keyword`.

## Slice 11 (11-29): roam map reads, session + album + tiles, roam session writes, territory, roam extras, 25 paths

| path | method / params | test | status |
|---|---|---|---|
| `/api/roam/pois` | GET `lat, lng, radius` | `K60RoamMapContractTests.testPoisIsGetWithLatLngRadiusAndDecodesSupportedPlaces` | pinned (`id, name, lat/lng, type, radiusM, address, description, tags, coverImg, xp, found, pendingRedeem, nodeLevel`; unknown `type` dropped) |
| `/api/roam/hangout/nearby` | GET `lat, lng, radius` | `K60RoamMapContractTests.testHangoutNearbyIsGetWithLatLngRadiusAndDecodesEventsWithoutRetiredHangouts` | pinned (items `id, kind, title/name, description, latitude/lat, addressName, startDate, distance, productType`; `radius, suggestedRadius, suggestedCount`; retired `hangout` rows dropped) |
| `/api/roam/nearby-runners` | POST multipart `lat, lng, radius` | `K60RoamMapContractTests.testNearbyRunnersIsMultipartPostWithLatLngRadiusAndDecodesCoarseRunners` | pinned (`memberId, nickname, explorePct, shops, elapsedSec`; coordinates cut to 3 decimals) |
| `/api/roam/nearby-exploreday` | GET `lat, lng` | `K60RoamMapContractTests.testNearbyExploreDayIsGetWithLatLngOnlyAndDecodesCandidate` | pinned (`activityId` string or number, `title, subtitle, meetingPoint, distanceM`) |
| `/api/roam/entry/nearby` | GET `lat, lng, radius=3000` (guest variant has no `Authorization`) | `K60RoamMapContractTests.testEntryNearbyIsGetWithFixedRadiusAndDecodesActivityPeek` | pinned (`name, picUrl, topicId, productType, viewerHasTicket, addressName, distance, startDate, endDate, postImages`; echoed radius) |
| `/api/roam/session` | GET `sessionId` (or `clientSessionKey`) | `K60RoamMapContractTests.testSessionIsGetWithSessionIDAndDecodesFinishedSettlement` | pinned (`state, sessionId, clientSessionKey, resultComplete`, result `tileXp, poiXp, totalXp, newTiles, newPois, tilesEver, medal, sessionShops, shopMedal, routeStory`) |
| `/api/roam/stamp/list` | POST multipart `pageNum, pageSize` | `K60RoamMapContractTests.testStampListIsMultipartPostWithPageAndDecodesVisibleAlbum` | pinned (`total, pageNum, pageSize`, list `id, picUrl, caption, kind, checkState, createTime`) |
| `/api/roam/tiles/page` | GET `afterId, limit` | `K60RoamMapContractTests.testTilesPageIsGetWithAfterIDAndLimitAndDecodesCursor` | pinned (`tiles, nextAfterId, hasMore`) |
| `/api/roam/tiles` | GET optional `limit` | `K60RoamMapContractTests.testTilesIsGetWithOptionalLimitAndDecodesStringAndObjectRows` | pinned (string rows and `tileKey`/`key` objects) |
| `/api/roam/reveal` | POST multipart `sessionId, tiles` (live service adds `clientSessionKey`) | `K60RoamMapContractTests.testRevealIsMultipartPostWithSessionIDAndTilesAndDecodesNewlyRevealed` | pinned (`sessionId, newlyRevealed`; descriptor `productionEnabled` stays false) |
| `/api/roam/poi/discover` | POST multipart `sessionId, poiId, lat, lng` | `K60RoamMapContractTests.testPoiDiscoverIsMultipartPostWithSessionPoiAndFixAndDecodesDiscovery` | pinned (`discovered, poiId, meaning`; `xp` deliberately not exposed) |
| `/api/roam/shop/visit` | POST multipart `sessionId, sourceType, sourceId, lat, lng` | `K60RoamMapContractTests.testShopVisitIsMultipartPostWithSessionSourceAndFixAndDecodesRecorded` | pinned (`recorded`) |
| `/api/roam/finish` | POST multipart `sessionId, poiIds, distanceM, track` | `K60RoamMapContractTests.testFinishIsMultipartPostWithSessionPoisDistanceAndTrack` | pinned (envelope-only reply; settlement read back from `/session`) |
| `/api/roam/presence` | POST multipart `sessionId, lat, lng, explorePct` | `K60RoamMapContractTests.testPresenceIsMultipartPostWithSessionFixAndExplorePctAndStaysOff` | request shape (envelope-only; `RoamExperienceCapabilities.presence` stays false) |
| `/api/roam/checkin` | POST multipart `name, poiLat, poiLng, curLat, curLng` | `K60RoamMapContractTests.testCheckinIsMultipartPostWithNamePoiAndCurrentFixAndDecodesLitDisposition` | pinned (`tooFar, participating, poiId, firstVisit, xp` → disposition) |
| `/api/roam/stamp/create` | POST multipart `picUrl, caption, idempotencyKey` | `K60RoamMapContractTests.testStampCreateIsMultipartPostWithPictureCaptionAndIdempotencyKeyAndDecodesID` | pinned (`id, idempotent`) |
| `/api/roam/stamp/exchange` | POST multipart `givenStampId` | `K60RoamMapContractTests.testStampExchangeIsMultipartPostWithGivenStampIDAndDecodesReceivedStamp` | pinned (`exchanged, reason, idempotent`, `stamp{id, picUrl, caption, kind, checkState, createTime}`) |
| `/api/roam/territory/nearby` | GET `lat, lng, radius, boardId, regionId` (+`seasonId`) | `K60RoamMapContractTests.testTerritoryNearbyIsGetWithLatLngRadiusRegionAndDecodesLiveTerritoriesKey` | pinned (live `territories` key; owner, status, protection, toll/revenue points, district name/colour, deed serial) |
| `/api/roam/territory/claim` | POST JSON `requestId, lat, lng, accuracyM, photoUrl, poiId, boardId` (nil keys omitted) | `K60RoamMapContractTests.testTerritoryClaimIsJSONPostWithRequestFixPhotoAndPlaceAndDecodesProtection` | pinned (points only; `plausibilityStatus, proofMethod, protectionSeconds, protectedUntilMillis`) |
| `/api/roam/territory/checkin` | POST JSON `requestId, territoryId, lat, lng` | `K60RoamMapContractTests.testTerritoryCheckinIsJSONPostWithRequestTerritoryAndFixAndDecodesPointsToll` | pinned (`selfVisit, cooldownActive, visitorPointsSpent, ownerRevenuePoints, revenueMode=POINTS`) |
| `/api/roam/territory/leaderboard` | GET `regionId, limit` (+`boardId, seasonId`) | `K60RoamMapContractTests.testTerritoryLeaderboardIsGetWithRegionAndLimitAndDecodesLeadersAndTopTerritories` | pinned (`leaders`, `topTerritories`) |
| `/api/roam/territory/my` | GET, no query/body | `K60RoamMapContractTests.testTerritoryMyIsBodylessGetWithoutQueryAndDecodesOwnedRows` | pinned (`territoryId, title, claimPhotoUrl, revenueMode, version, claimedAtMillis`…) |
| `/api/roam/session/records` | POST url-encoded `sessionId, clientSessionKey, records` | `K60RoamMapContractTests.testSessionRecordsIsFormPostWithSessionKeyAndRecordsAndRequiresEcho` | pinned (accepted only on `sessionId` + `CLIENT_REPORTED` + `acceptedRecords` echo) |
| `/api/roam/share/revoke` | POST url-encoded, empty body | `K60RoamMapContractTests.testShareRevokeIsEmptyFormPostAndReportsSuccess` | pinned (envelope-only reply) |
| `/api/roam/shop/visitors` | POST url-encoded `sourceType, sourceIds` (comma list, ≤20) | `K60RoamMapContractTests.testShopVisitorsIsFormPostWithSourceTypeAndIDsAndDecodesFaceStack` | pinned (`sourceId, total, avatars`; http(s) faces only, ≤5; `total ≤ 0` dropped) |

Roam writes go through `RoamService.writeMutation`, the same transport path the live client uses; no `productionEnabled` value or `RoamExperienceCapabilities` switch changed. Territory is points only (`revenueMode == POINTS`). No Core model change: the fields the MP `pages/roam/index` page shows (runner card, place card, entry peek, shop visitors, settlement) were already decoded; the runner card's avatar is intentionally not held (privacy whitelist).

## Slice 12 (11-29): roam passport, template adoption + location todos, public template reads, template report catalog, 20 paths

| path | method / params | test | status |
|---|---|---|---|
| `/api/roam/passport/history` | GET `before` (optional, Long-ID string), `limit=30` | `K60RoamPassportContractTests.testPassportHistoryIsGetWithBeforeAndLimitAndDecodesLongIDRows`, `testPassportHistoryFirstPageSendsOnlyLimit` | pinned (through `RoamPassportHistoryReader` + read grant; decodes `items[sessionId, startedAt, finishedAt, distanceM, shops, track]`, `hasMore`, `nextBefore`) |
| `/api/roam/passport/record` | GET `sessionId` | `K60RoamPassportContractTests.testPassportRecordIsGetWithSessionIDAndDecodesOneFact` | pinned |
| `/api/roam/passport/summary` | GET (no query) | `K60RoamPassportContractTests.testPassportSummaryIsBareGetAndDecodesServerTotals` | pinned (decodes `trips, distanceM, days, shops`; also the Roam home passport card text) |
| `/api/template/adoption-source` | GET `originalTemplateId, scope` | `K60TemplateAdoptionContractTests.testAdoptionSourceDraftAndDetailPinMethodsParamsAndDecodedDraft` | pinned |
| `/api/template/adopt-draft` | POST JSON `requestId, originalTemplateId, sourceVersion, scope` | same test | pinned (request ID minted once and journaled before send) |
| `/api/template/adoption-detail` | GET `requestId, scope` | same test | pinned (decodes `id, title, advancedConfigJson`) |
| `/api/template/adoption-receipt` | GET `requestId, scope` | `K60TemplateAdoptionContractTests.testAdoptionReceiptIsGetWithRequestIDAndScopeAndDecodesRejectedReason` | pinned (`REJECTED` + `ADOPTION_CAPABILITY_LOCKED` → MP copy; no resubmit) |
| `/api/template/author-myinfo` | POST form `id, scope` (my scope) | `K60TemplateAdoptionContractTests.testAuthorMyInfoIsFormPostWithIDAndMyScopeAndDecodesOwnTemplate` | pinned |
| `/api/template/author-info` | POST form `id, scope=""` | `K60TemplateAdoptionContractTests.testAuthorInfoIsFormPostWithIDAndEmptyScopeAndDecodesPublicTemplate` | pinned |
| `/api/template/topic-template/binding-status` | POST form `topicId, scope` | `K60TemplateAdoptionContractTests.testBindingStatusIsFormPostWithTopicAndScopeAndDecodesLocationTodos` | pinned (decodes slots, bindings, issues, source topic/revision, `bindingIntent`) |
| `/api/template/topic-template/binding` | POST form `topicId, scope, slotKey, nodeId, expectedRevision?` | `K60TemplateAdoptionContractTests.testBindingIsFormPostWithTopicScopeSlotNodeAndExpectedRevision` | pinned (envelope-only reply) |
| `/api/template/topic-template/save-as` | POST form `id, scope` | `K60TemplateAdoptionContractTests.testSaveAsIsFormPostWithIDAndScopeOnly` | pinned (envelope-only reply) |
| `/api/template/{id}/market-submit` | POST form `scope` | `K60TemplateAdoptionContractTests.testMarketSubmitIsFormPostWithIDInPathAndScopeOnly` | pinned (envelope-only reply) |
| `/api/template/homeData` | POST JSON `{}` | `K60TemplateDiscoveryContractTests.testTemplateHomeIsJSONPostWithEmptyObjectAndDecodesAllShelves` | pinned (decodes `total`, `categoryList`, banner/latest/recommend/mustPlay/hot lists) |
| `/api/template/list` | POST multipart `pageNum, pageSize=50, keyword?, pack_type?` | `K60TemplateDiscoveryContractTests.testPlayTemplateListIsMultipartPostWithPagingKeywordPackAndDecodesRows` | pinned (guest read: no `Authorization`) |
| `/api/template/info` | POST multipart `id` | `K60TemplateDiscoveryContractTests.testPlayTemplateInfoIsMultipartPostWithIDOnlyAndDecodesDetailAndExtras`, `testPlayTemplateInfoRefusalMapsTheServerMessage` | pinned (MP `templatedetail` fields: rules, story, question, rating, commentCount, validationMethodStr, options A–D, categories, gallery, memberId, productType) |
| `/api/template/topic-template/list` | POST JSON `{}` | `K60TemplateDiscoveryContractTests.testTopicTemplateListIsJSONPostWithEmptyObjectAndDecodesRouteRows` | pinned |
| `/api/template/topic-template/info` | POST multipart `id` | `K60TemplateDiscoveryContractTests.testTopicTemplateInfoIsMultipartPostWithIDOnlyAndDecodesPublicDetail` | pinned (incl. `finishMedalName/Img`, `playerPromise`, `isOfficial`) |
| `/api/template/report` | catalog (library target) | `K60TemplateDiscoveryContractTests.testTemplateReportPathsArePinnedPerTargetKind` | catalog pin (MP P-42 removed the report row; no player sender) |
| `/api/template/personal-report` | catalog (member target) | same test | catalog pin |

No Core model change: the MP `templatedetail` and passport fields are all already decoded.

## Slice 13 (11-29): template authoring, roam presence/share/received stamps, team original-request, wallet + withdrawal, space, referral landing, 21 paths

| path | method / params | test | status |
|---|---|---|---|
| `/api/template/draft` | POST JSON, authored fields `title, description, isSync, players, duration, categoryId, validationMethod` (no `id`/`scope` for a player) | `K60TemplateAuthoringContractTests.testDraftIsJSONPostWithAuthoredFieldsAndDecodesMemberTemplateID`, `testDraftRefusalKeepsTheServerMessage` | pinned (decodes `data.id`; code 500 keeps the server `msg`) |
| `/api/template/publish` | POST JSON, same fields | `K60TemplateAuthoringContractTests.testPublishIsJSONPostWithSameFieldsAndDecodesBareMemberTemplateID` | pinned (bare `data` Long) |
| `/api/template/author-requests/submit` | POST JSON `protocolVersion, requestId, payloadSHA256, payloadBase64Chunks` (inner `originalPath=api/template/draft`, `fields`) | `K60TemplateAuthoringContractTests.testAuthorRequestSubmitIsJSONPostWithEnvelopeAndDecodesCommittedReceipt` | pinned (decodes `state=COMMITTED`, `originalResult.memberTemplateId`, `auditState`, `auditActions`, `postProcessing`) |
| `/api/template/author-requests/read` | POST JSON `protocolVersion, requestId, payloadSHA256` | `K60TemplateAuthoringContractTests.testAuthorRequestReadIsJSONPostWithIdentityOnlyAndDecodesRejectedReason` | pinned (`REJECTED` → trimmed `rejectionMessage`) |
| `/api/template/delete` | POST multipart `template_id` (merchant adds `scope`) | `K60TemplateAuthoringContractTests.testDeleteIsMultipartPostWithTemplateIDOnly` | pinned (envelope-only reply) |
| `/api/template/updateLibraryStatus` | POST multipart `template_id, status` (1 list / 3 delist; never `publish_status`) | `K60TemplateAuthoringContractTests.testUpdateLibraryStatusIsMultipartPostWithTemplateIDAndStatusNeverPublishStatus` | pinned (envelope-only reply) |
| `/api/template/my-list` | POST multipart `is_quote, keyword, category_id` (blank), `pageNum=1, pageSize=100` (merchant adds `scope`) | `K60TemplateAuthoringContractTests.testMyListIsMultipartPostWithBlankFiltersAndPageAndDecodesRows`, `testMerchantMyListAddsScopeOnly` | pinned (rows `id, title, imgUrl, players, duration, categoryId, validationMethod, status, publishStatus, useNum`) |
| `/api/template/myinfo` | POST multipart `id` | `K60TemplateAuthoringContractTests.testMyInfoIsMultipartPostWithIDOnlyAndDecodesOwnTemplateDetail` | pinned (`PlayerJourneyService.memberTemplate`; `memberId, draftStatus, reason`, `imgUrl` gallery, `storyJson`) |
| `/api/template/topic-template/use` | POST multipart `id, scope?, bindingIntent?, sourceContentRevisionId?, requestId` | `K60TemplateAuthoringContractTests.testTopicTemplateUseIsMultipartPostWithIDScopeIntentRevisionRequestIDAndDecodesCopy`, `testTopicTemplateUseRefusalIsFailedWithServerMessage` | pinned (`topicId`, source IDs, `bindingIntent`, `pendingRebindSlotKeys`, `bindingIssues`) |
| `/api/roam/presence-visibility` | GET `sessionId`; POST form `sessionId, visible, consentVersion` (enable needs consent; disable sends empty session/consent) | `K60RoamShareContractTests.testPresenceReadIsGetWithSessionIDOnlyAndDecodesBoolean`, `testPresenceEnableIsFormPostWithSessionVisibleAndConsentVersionAndNeedsEcho`, `testPresenceDisableIsFormPostWithVisibleFalseAndEmptySessionAndConsent` | pinned (`data` Bool echo; rejection keeps `msg`) |
| `/api/roam/share/snapshot` | POST multipart `clientTs, sessionId, snapshot` (JSON `routeName, time, medal, shopMedalName, track, pois, distance, explorePct, shops`); receiver GET `token` only, no Authorization | `K60RoamShareContractTests.testSharePublishIsMultipartPostWithClientTsSessionAndSnapshotAndDecodesToken`, `testShareReceiverReadIsAnonymousGetWithTokenOnlyAndDecodesFootprint` | pinned (32-hex `data.token`; receiver decodes the footprint card fields) |
| `/api/roam/stamp/received` | POST multipart `pageNum, pageSize` | `K60RoamShareContractTests.testReceivedStampsIsMultipartPostWithPagingOnlyAndDecodesStampRows` | pinned (`id, picUrl, caption, kind, checkState, createTime`, `total/pageNum/pageSize`) |
| `/api/team/original-request` | POST JSON `requestId, action, expectedTeamId, body{teamId, peers}`; recovery GET `requestId` only | `K60TeamOriginalRequestContractTests.testOriginalRequestWriteIsJSONPostWithEnvelopeAndDecodesIssuedOffers`, `testOriginalRequestRecoverIsGetWithRequestIDOnlyAndDecodesRejectedReceipt` | pinned (`contract, outcome, requestId, teamId, targetKey, requestFingerprint, errorCode, friendOffer.offers[offer_id, peer_id]`) |
| `/api/wallet/stages` | POST JSON `{}` | `K60WalletContractTests.testStagesIsJSONPostWithEmptyObjectAndDecodesPendingDisputedWithdrawableAndPeriods` | pinned (`pendingSettlement, disputed, withdrawable, complaintPeriod[availableDate, amount]`, `currency`) |
| `/api/withdrawal/list` | POST url-encoded `pageNum, pageSize=10` (older read: no body) | `K60WalletContractTests.testWithdrawalListHistoryIsURLEncodedPostWithPageNumAndPageSizeAndDecodesRows`, `testWithdrawalListLegacyReadIsBodylessPostAndDecodesRecordSheetFields` | pinned (`rows, total`; `withdrawalAmount, status, bankAccount` (masked), `createTime, currency, receivedAmount`) |
| `/api/withdrawal/create` | POST JSON `requestId, withdrawalAmount, challengeId, realname, bankName, bankAccount, mobilephone` | `K60WalletContractTests.testWithdrawalCreateIsJSONPostWithWithdrawalAmountChallengeAndSameRequestID`, `testWithdrawalCreateIsNeverSentByTheDormantDefaultAdapter` | request shape only (money write; recording transport, switches unchanged, default adapter sends nothing) |
| `/api/wallet/withdraw` | catalog only | `K60WalletContractTests.testWalletWithdrawIsACatalogOnlyWithdrawalWriteForcedOffInChina` | catalog pin (no Core sender; forced off, not admitted in China) |
| `/api/space/join-pause` | POST JSON `guild_kind, guild_id, paused, paused_until?, reason, request_id` | `K60SpaceContractTests.testJoinPauseIsJSONPostWithGuildKindIDPausedUntilReasonRequestIDAndDecodesPausedState`, `testJoinResumeOmitsPausedUntilAndRejectsAMismatchedEcho` | pinned (`join_paused, guild_id, paused_until`) |
| `/api/space/leave` | POST JSON `guild_kind, guild_id, request_id` | `K60SpaceContractTests.testLeaveIsJSONPostWithGuildKindIDAndRequestIDAndDecodesLeft`, `testLeaveWithoutLeftTrueIsRefusedAndNothingIsResent` | pinned (`left, guild_id`) |
| `/api/referral/landing/referral` | POST JSON `token` only | `K60ReferralContractTests.testReferralLandingIsJSONPostWithTokenOnlyAndDecodesInviterExpiryAndRegistration` | pinned (`state, inviter{nickname, avatar}, target, expiresAt, registrationState, freeSelfPlay, nextAction`; read only, no claim) |
| `/api/referral/landing/gift` | POST JSON `token` only | `K60ReferralContractTests.testGiftLandingIsJSONPostWithTokenOnlyAndDecodesStateProductExpiryAndRecipient`, `testLandingCatalogRowsAreJSONPostsOutsideTheMoneySwitch`, `testLandingWithoutTheInviteGrantSendsNothing` | pinned (`state, product, claimExpiresAt, recipientBound`) |

No Core model change: every fixture field was already decoded.

## Slice 14 (11-29): topic creator editor, topic list + favorites, topic actions, topic pricing, 26 paths

| path | method / params | test | status |
|---|---|---|---|
| `/api/topic/author-edit-detail` | POST form `id, scope?` | `K60TopicCreatorEditorContractTests.testAuthorEditDetailIsFormPostWithIDAndScopeAndDecodesDraftTopic` | pinned (`topic{id, name, configVersion}`, `isDraft`, chapters count, `journeyRules`) |
| `/api/topic/author-saved-detail` | POST form `id` (personal scope sends no `scope`) | `K60TopicCreatorEditorContractTests.testAuthorSavedDetailIsFormPostWithIDOnlyForPersonalScopeAndReadsRulesFromTopic` | pinned (`journeyRulesJson` fallback) |
| `/api/topic/attribute-binding` | GET `topicId, scope` | `K60TopicCreatorEditorContractTests.testAttributeBindingIsGetWithTopicIDAndScopeAndDecodesRegistryRowsWithDisplayFields`, `testAttributeBindingWithAnotherConfigVersionIsRefusedAsStale` | pinned (`registryVersion`, definitions incl. MP 定义差异 fields `color, sortOrder, rulesJson`; stale configVersion refused) |
| `/api/topic/play-setup` | GET `topicId, scope`; PUT JSON `topicId, scope, playWindow{mode, start, end}, prepItems` | `K60TopicCreatorEditorContractTests.testPlaySetupIsGetWithTopicIDAndScopeAndDecodesCustomWindowAndPrepItems`, `testSavePlaySetupIsJSONPutWithTopicScopeWindowAndPrepItems` | pinned (`02:00` ↔ `次日 02:00`; blank prep items dropped) |
| `/api/topic/state-keys` | GET `topicId, scope`; DELETE query `topicId, scope, key` (no body) | `K60TopicCreatorEditorContractTests.testStateKeysListIsGetWithTopicIDAndScopeAndDecodesRowsWithUsedIn`, `testDeleteStateKeyIsDeleteWithTopicScopeAndKeyInQueryOnly`, `testDeleteStateKeyRefusalKeepsTheServerUsedInSentence` | pinned (`stateKey/id, label, usedIn`, kind prefix; refusal keeps 引用位置 sentence) |
| `/api/topic/state-keys/named` | POST JSON `topicId, scope, kind, label` | `K60TopicCreatorEditorContractTests.testNamedStateKeyIsJSONPostWithTopicScopeKindLabelAndDecodesServerKey` | pinned (server-named `key`, `label`) |
| `/api/topic/state-keys/{}` | PUT JSON `topicId, scope, key` (read row, only `label` replaced) | `K60TopicCreatorEditorContractTests.testRenameStateKeyIsJSONPutOnTheKeyPathWithTheReadRowAndOnlyLabelReplaced` | pinned (envelope-only reply) |
| `/api/topic/share-code` | POST form `id` only | `K60TopicCreatorEditorContractTests.testShareCodeIsFormPostWithIDOnlyEvenInAClubScopeAndDecodesQRCodeURL` | pinned (`qrcodeUrl`) |
| `/api/topic/host-qrcode` | POST form `id, scope` (blank when personal) | `K60TopicCreatorEditorContractTests.testHostQRCodeIsFormPostWithIDAndScopeAndDecodesQRCodeURL` | pinned (`qrcodeUrl`) |
| `/api/topic/invite-chapters` | POST form `id, scope` | `K60TopicCreatorEditorContractTests.testInviteChaptersIsFormPostWithIDAndScopeAndDecodesOnlyDecimalIDRows` | pinned (`chapters[id, name]`, non-decimal IDs dropped) |
| `/api/topic/publish-draft` | POST form `id, scope, publishRequestId, configVersion?, registryVersion?` | `K60TopicCreatorEditorContractTests.testPublishDraftIsFormPostWithIDScopeVersionsAndRequestIDAndDecodesReviewReceipt`, `testPublishDraftWithoutVersionsSendsOnlyIDScopeAndRequestID` | pinned (`reviewState`, `contentRevisionNo`) |
| `/api/topic/chapter/supply-terms` | POST form `chapterId, termsMode, maxMerchant, perkMinValue? (PERK only), scope?` | `K60TopicCreatorEditorContractTests.testSupplyTermsIsFormPostWithChapterModeMaxMerchantPerkMinValueAndScope`, `testTrafficSupplyTermsDropPerkMinValueAndPersonalScopeSendsNone` | pinned (envelope-only reply; REVSHARE tier not in this grant) |
| `/api/topic/list` | POST multipart `is_my, pageNum, pageSize, keyword?, category_id?, is_recommend?, sort_type?`; discover search URL-encoded `keyword, pageNum, pageSize, category_id?` (no `is_my`) | `K60TopicContentContractTests.testTopicListIsMultipartPostWithIsMyPagingFiltersAndDecodesTopicCardFields`, `testTopicListDefaultQuerySendsOnlyIsMyAndPaging`, `testDiscoverSearchTopicLaneIsURLEncodedPostWithoutIsMy` | pinned (`TopicSummary`: `id, name, imgUrl, description, minAmout, addressName, isRecommend, isLike, likeNum, locationCount, sysCategoryList, clubName, statusLabel, productType, enrollCount`) |
| `/api/topic/like_list` | POST multipart `pageNum, pageSize` | `K60TopicContentContractTests.testLikeListIsMultipartPostWithPagingOnlyAndDecodesFavoriteTopicRows`, `testLikeListAcceptsABareDataArray` | pinned (`data.rows` or bare `data` array; favorites category/club label) |
| `/api/topic/like` | POST URL-encoded `id, type` (1/0) | `K60TopicContentContractTests.testLikeIsURLEncodedPostWithIDAndTypeOnlyRequestShape` | request shape only (host grant stays off) |
| `/api/topic/beta/graduate` | POST URL-encoded `topicId` | `K60TopicContentContractTests.testBetaGraduateIsURLEncodedPostWithTopicIDOnly` | request shape only |
| `/api/topic/transfer-to-club` | POST URL-encoded `topicId, clubId` (not JSON) | `K60TopicContentContractTests.testTransferToClubIsURLEncodedPostWithTopicIDAndClubIDNotJSON` | request shape only |
| `/api/topic/recruit-slot-qrcode` | POST URL-encoded `id, chapterId, scope` | `K60TopicContentContractTests.testRecruitSlotQRCodeIsURLEncodedPostWithIDChapterIDAndScope` | request shape only |
| `/api/topic/pricing/sale-status` | GET `topicId` (+ `scope` when non-blank) | `K60TopicContentContractTests.testSaleStatusIsGetWithTopicIDOnlyAndDecodesTheMessage`, `testPricingRefusalKeepsTheServerSentence` | pinned (through `PlayerContentGapService`; `message` is the MP 售卖状态 line) |
| `/api/topic/pricing/settlement-pending` | GET `topicId` (+ `scope` first when non-blank) | `K60TopicContentContractTests.testSettlementPendingIsGetWithTopicIDAndDecodesRowsThePricingPageShows` | pinned (rows `topicId, activityName, money, reason` = MP 结算待处理) |
| `/api/topic/pricing/preview` | POST JSON `topicId, subType, scope?, leadCost, teamSize` (cost keys only when guided) | `K60TopicContentContractTests.testPricingPreviewIsJSONPostWithTopicSubTypeScopeAndGuidedCostKeys` | request shape only |
| `/api/topic/pricing/confirm` | POST JSON `topicId, scope?, guidedPrice?, ticketPrices[ticketId, price], leadCost, teamSize, selfPrice?` | `K60TopicContentContractTests.testPricingConfirmIsJSONPostWithFinalPriceTicketRowsAndCostKeysRequestShapeOnly` | request shape only (final-price save, not a payment; `pricingGrantEnabled` unchanged) |
| `/api/topic/fe/sale-readiness` | constant only | `K60TopicContentContractTests.testAuthorSaleAndSelfSupplyPathsArePinnedConstantsThatNeverSend` | catalog pin (no Core sender) |
| `/api/topic/fe/publish-for-sale` | constant only | same test | catalog pin (no Core sender) |
| `/api/topic/chapter/self-supply` | constant only | same test | catalog pin (no Core sender) |
| `/api/topic/chapter/self-supply/withdraw` | constant only | same test | catalog pin (no Core sender) |

No Core model change: the MP fabu / pricing / favorites fields were all already decoded (sale-status and settlement-pending are read as raw `PlayWireValue` by the pricing page, as the MP does).

## Slice 15 (11-29): platform pass, topic cover reads/upload, topic author reads, explore completion, 15 paths

| path | method / params | test | status |
|---|---|---|---|
| `/api/platform-pass` | GET, no query (merchant: nothing sent) | `K60PlatformPassContractTests.testOverviewIsBareGetAndDecodesPlansHoldingChannelsAndTerms`, `testOverviewForMerchantSendsNothing` | pinned (`enabled, libraryCount, plans[planCode, priceFen, validDays], channels.jsapi/xpay, holding{active, planLabel, daysTotal, daysRemaining, teammateBenefit, badge}, terms[]`) |
| `/api/platform-pass/library` | GET `limit, productType` | `K60PlatformPassContractTests.testLibraryIsGetWithLimitAndProductTypeAndDecodesCards` | pinned (`enabled, covered`, row `topicId, name, productType, totalTime, addressName, imgUrl`) |
| `/api/platform-pass/orders` | GET `limit` (POST purchase stays refused) | `K60PlatformPassContractTests.testPassOrdersIsGetWithLimitAndDecodesSubscriptionRows` | pinned (`orderNo, planCode, validDays, status, priceFen, paidTime/createdTime, validTo`) |
| `/api/platform-pass/orders/{orderNo}` | GET, no query; `/` in orderNo refused before send | `K60PlatformPassContractTests.testPassOrderDetailIsBareGetWithOrderNoInPathAndDecodesRefund`, `testPassOrderDetailRefusesPathBreakingOrderNoBeforeSending` | pinned (`refund{reviewStatus, refundedFen, decidedTime}`) |
| `/api/platform-pass/orders/{orderNo}/cancel` | POST JSON `{}` | `K60PlatformPassContractTests.testCancelIsJSONPostWithEmptyObjectBody` | request shape only (order-write switch off) |
| `/api/platform-pass/orders/{orderNo}/confirm` | POST JSON `{}` | `K60PlatformPassContractTests.testConfirmIsJSONPostWithEmptyObjectBody` | request shape only |
| `/api/platform-pass/orders/{orderNo}/refund-apply` | POST JSON `reason` (trimmed) | `K60PlatformPassContractTests.testRefundApplyIsJSONPostWithTrimmedReasonOnlyAndDecodesOrderEnvelope` | request shape only (+ `decodeOrderEnvelope`) |
| `/api/platform-pass/orders/{orderNo}/pay` | POST JSON `jsCode` | `K60PlatformPassContractTests.testPayIsJSONPostWithJSCodeOnlyAndRefusedWhilePaymentIsOff` | request shape only (refused with payment off; shape via TEST-only derivation, reset in `defer`) |
| `/api/topic/cover/selection/current` | GET `topicId` | `K60TopicCoverContractTests.testSelectionCurrentIsGetWithTopicIDAndDecodesAvailableDisplay` | pinned (`topicConfigVersion, selectionVersion, contentSlotId, selectedAtConfigVersion, selectionState, assetAvailability, display{assetReference, displayReference}`) |
| `/api/topic/cover/upload` | POST multipart, one part `file` (`cover.jpg`, `image/jpeg`) | `K60TopicCoverContractTests.testUploadIsMultipartPostWithSingleFilePartAndDecodesAsset` | pinned (author-only approval seam) |
| `/api/topic/cover/{assetId}/content` | GET `sourceVersion, contentHash` | `K60TopicCoverContractTests.testContentIsGetOnAssetPathWithSourceVersionAndHashAndReturnsVerifiedBytes` | pinned (bytes verified against `contentHash`) |
| `/api/topic/cancel_preview` | POST multipart `id` (+ `scope` when given) | `K60TopicLifecycleContractTests.testCancelPreviewIsMultipartPostWithIDAndScopeAndDecodesPaidPlayers`, `testCancelPreviewWithoutPaidPlayersIsIncompleteNotZero` | pinned (`paidPlayers`; missing is `incomplete`, never 0) |
| `/api/topic/xp-budget` | POST multipart `topic_id` | `K60TopicLifecycleContractTests.testXPBudgetIsMultipartPostWithTopicIDAndDecodesPerNodeBudget` | pinned (`budget, totalXp, over, overBy, remain, perNode[nodeId, name, xp]`) |
| `/api/topic/free-explore/visit-config` | GET `topicId`; POST JSON `nodeId, visitCheck, visitRadius` | `K60TopicLifecycleContractTests.testVisitConfigReadIsGetWithTopicIDAndDecodesRows`, `testVisitConfigWriteIsJSONPostWithNodeCheckAndRadius` | pinned (`nodeId, name, chapterId, visitCheck, visitRadius, hasCoordinates`) |
| `/api/registration/explore-completion` | POST multipart `id` only | `K60RegistrationContractTests.testExploreCompletionIsMultipartPostWithIDOnlyAndDecodesStampsAwardsAndRevisit` | pinned (`registrationId, topicId, completed, required/redeemedChapterCount, stamps[], awards{credited, points, earnedXp, couponGranted, items[]}, revisit{club*, followed, joined, nextEdition}`) |

No Core model change: every field in these fixtures was already decoded. `api/verify/citynode/receipt` is merchant redemption (`MerchantBusinessSession`), so it is deferred-merchant.

## Slice 16 (11-29): registration quote / create / reads / lifecycle and pay request shapes, 16 paths

| path | method / params | test | status |
|---|---|---|---|
| `/api/registration/quote` | POST JSON `ownerType, ownerId, ticketId, isUsePoint, childAge` | `K60RegistrationContractTests.testQuoteIsJSONPostWithOwnerTicketPointsChildAgeAndDecodesPriceDeliveryAndMarketing` | pinned (`payAmount, pointsUsed, pointsDeductYuan, pointsBalance, couponDeductYuan, clubMember, quoteSign, prioritySignupEnabled, refundDeadline, refundableNow, coveredByPass, delivery{purchaseKind, ticketName, needAudit, serviceStart/EndAt, beneficiaryKind, refundRule}, marketingSign, listAmount, marketingDiscountAmount, marketingAdjustments (zero rows dropped), completeRewardCoupon, paymentChannels, currency` = MP baoming quote-view) |
| `/api/registration/create` | POST JSON `ownerType, ownerId, ticketId, realName, phone, participateDate, isUsePoint, childAge, quoteSign, marketingSign, payChannel=APP, requestId` | `K60RegistrationContractTests.testCreateIsJSONPostEchoingQuoteSignMarketingSignAndRequestIDAndDecodesRegistration` | pinned (recording transport, nothing paid; `registrationId, registrationNo, payableAmount` (numeric string), `payParams`) |
| `/api/registration/info` | POST multipart `id` only | `K60RegistrationContractTests.testInfoIsMultipartPostWithIDOnlyAndDecodesLifecycleDetail` | pinned (`OrderLifecycleService`: statuses, `registrationNo, payableAmount, ticketName, purchaseKind→GUIDED_TICKET, paymentTime`, activity `name, memberId, teamMode, teamMaxMembers, startDate`, `refundInfo{refundable, reason, deadline}`, `paymentChannels`, `currency` upper-cased) |
| `/api/registration/list` | POST multipart `owner_type=3, pageNum, pageSize, status=0` | `K60RegistrationContractTests.testListIsMultipartPostWithPagingOwnerTypeStatusAndDecodesHistoryRows` | pinned (`rows/total`; activity + topic rows: title, source mode, start date, address, cover, club, points, actual paid, pending pay, topic owner) |
| `/api/registration/original-event` | POST multipart `id` only, after `info` matches | `K60RegistrationContractTests.testOriginalEventIsMultipartPostWithIDOnlyAfterInfoAndMapsTheOrderAuditRow` | pinned (`ProfileOrderEventHost`: ORDER audit row `requestId, targetType, targetId, action, afterJson` mapped to the opened order) |
| `/api/registration/my-joined` | POST, no body | `K60RegistrationContractTests.testMyJoinedIsBodylessPostAndDecodesParticipationRows` | pinned (MP mycanyu list: `sourceName, sourceAddress`, cover, topic/activity, free-explore, source id, verification status, play entry) |
| `/api/registration/join_info` | POST URL-encoded `member_id` | `K60RegistrationContractTests.testJoinInfoIsURLEncodedPostWithMemberIDAndDecodesTheJoin` | pinned (`id, title`; `data:null` → `{id:0}`, no join) |
| `/api/registration/count_by_date` | POST multipart `owner_type=1, owner_id` | `K60RegistrationContractTests.testCountByDateIsMultipartPostWithOwnerTypeAndOwnerIDAndDecodesDailyCounts` | pinned (dedicated approval seam; rows `participateDate, totalCount` incl. numeric string) |
| `/api/registration/cancel` | POST multipart `id` only (pending order only) | `K60RegistrationContractTests.testCancelIsMultipartPostWithIDOnlyForAPendingOrderRequestShape` | request shape only (paid order refused before build) |
| `/api/registration/cancel-refund` | POST multipart `id` only (paid + refundable only) | `K60RegistrationContractTests.testCancelRefundIsMultipartPostWithIDOnlyForAPaidRefundableOrderRequestShape` | request shape only (refund switch unchanged; non-refundable refused) |
| `/api/registration/pay/app` | POST multipart `id` only | `K60RegistrationContractTests.testPayAppParametersIsMultipartPostWithIDOnlyRequestShape` | request shape only (also `RegistrationAppPayTests`) |
| `/api/registration/pay` | POST multipart `id` only; refused while payment is off | `K60RegistrationContractTests.testStandardPayIsMultipartPostWithIDOnlyAndRefusedWhilePaymentIsOffRequestShape` | request shape only (TEST derivation reset in `defer`; decode `registrationId, registrationNo, paymentStatus, registrationStatus, payableAmount`) |
| `/api/registration/payment-readiness` | POST JSON `{}` | `K60RegistrationContractTests.testPaymentReadinessIsJSONPostWithEmptyObjectAndDecodesReadyAndSentence` | pinned (read, no money moves: `ready, message`) |
| `/api/registration/cancel-by-owner` | POST multipart `id` only | `K60RegistrationContractTests.testCancelByOwnerIsMultipartPostWithIDOnlyAndNeverDispatchesWithoutOfflineTransport` | request shape only (production composition refuses with `.disabled`) |
| `/api/registration/scan_group_member_ticket` | POST URL-encoded `code, activityId` | `K60RegistrationContractTests.testScanGroupMemberTicketIsURLEncodedPostWithCodeAndActivityIDAndKeepsTheEnvelope` | pinned (team lead scan; raw envelope `msg`, `data{memberName, seatNo}` kept for the MP classifier) |
| `/api/registration/xpay/confirm` | constant only | `K60RegistrationContractTests.testXPayConfirmIsAPinnedConstantWithNoPlayerSender` | catalog pin (no Core sender; virtual payment stays off) |

No Core model change: every MP baoming / mycanyu / order-detail field in these fixtures was already decoded. Merchant registration paths (`api/registration/merchant/{list,info,select,create,update,cancel}`, `scan_dynamic_code`, `scan_qr_code{,_chapter,_station}`) are merchant desk / content tools: deferred-merchant.

## Slice 17 (11-29): Alipay app pay, 2 paths

| path | method / params | test | status |
|---|---|---|---|
| `/api/pay/alipay/order` | POST multipart `id` only; refused while payment is off | `K60PayContractTests.testAlipayOrderIsMultipartPostWithIDOnlyAndRefusedWhilePaymentIsOffRequestShape` | request shape only (decode `registrationId, registrationNo, orderString`; `ORDER_EXPIRED` → expired with server sentence) |
| `/api/pay/alipay/query` | POST multipart `id` only (read, no money kind) | `K60PayContractTests.testAlipayQueryIsMultipartPostWithIDOnlyAndDecodesPaidStatusesAndTradeStatus` | pinned (`paid, paymentStatus, registrationStatus, tradeStatus`; `TRADE_CLOSED` = buyer did not pay) |

No Core model change. Switches unchanged.

## Slice 18 (11-29): play experience reads, hints, help ladder, tag revoke, orient session lifecycle, 25 paths

| path | method / params | test | status |
|---|---|---|---|
| `/api/play/nodes` | GET `topicId` (or `activityId`) | `K60PlayExperienceContractTests.testNodesIsGetWithTopicIDAndDecodesRouteAndExtras` | pinned |
| `/api/play/history` | GET `topicId, activityId` (0 for self-play) | `K60PlayExperienceContractTests.testHistoryIsGetWithTopicAndZeroActivityAndDecodesVisitedChapters` | pinned |
| `/api/play/route-state` | GET `activityId` (or `topicId`) | `K60PlayExperienceContractTests.testRouteStateIsGetWithActivityIDAndDecodesBranchGraph` | pinned |
| `/api/play/ending` | GET `topicId` (or `activityId`) | `K60PlayExperienceContractTests.testEndingIsGetWithTopicIDAndDecodesOpenerAndFragments` | pinned |
| `/api/play/leaderboard` | GET `activityId` (or `topicId`) | `K60PlayExperienceContractTests.testLeaderboardIsGetWithActivityIDAndDecodesRowsAndMe` | pinned |
| `/api/play/run-session` | GET `topicId` (or `activityId`) | `K60PlayExperienceContractTests.testRunSessionIsGetWithTopicIDAndDecodesPausedRecord` | pinned |
| `/api/play/run-session/list` | GET, no query | `K60PlayExperienceContractTests.testRunSessionListIsGetWithoutQueryAndDecodesContinueRows` | pinned |
| `/api/play/os/{topicId}` | GET, topic in path | `K60PlayExperienceContractTests.testOperatingSystemIsGetOnTopicPathAndKeepsTopicEcho` | pinned (raw `PlayWireValue`, topic echo checked) |
| `/api/play/action-context` | GET scope + `nodeId` | `K60PlayExperienceContractTests.testActionContextIsGetWithScopeAndNodeAndDecodesSharedRuntime` | pinned |
| `/api/play/content-manifest` | GET scope + `revisionId` | `K60PlayExperienceContractTests.testContentManifestIsGetWithTopicAndRevisionAndDecodesStationsAndAssets` | pinned |
| `/api/play/action-receipt` | GET scope + `nodeId, routeActionId` | `K60PlayExperienceContractTests.testActionReceiptIsGetWithScopeNodeAndActionIDAndDecodesConfirmedAndPending` | pinned (code 520 stays pending) |
| `/api/play/hint/unlock` | POST multipart scope + `nodeId` | `K60PlayExperienceContractTests.testHintUnlockIsMultipartPostWithScopeAndNodeAndDecodesHints` | pinned |
| `/api/play/puzzle/hint` | POST multipart scope + `nodeId, level` | `K60PlayExperienceContractTests.testPuzzleHintIsMultipartPostWithLevelAndDecodesScoreCap` | pinned |
| `/api/play/puzzle/reveal` | POST multipart scope + `nodeId, routeActionId, expectedRouteVersion` | `K60PlayExperienceContractTests.testPuzzleRevealIsMultipartPostWithRouteAdvanceFields` | pinned |
| `/api/play/help` | GET `runId, nodeId` | `K60PlayExperienceContractTests.testHelpIsGetWithRunAndNodeAndReturnsLayer` | pinned |
| `/api/play/help/receipt` | GET `runId, nodeId` | `K60PlayExperienceContractTests.testHelpReceiptIsGetWithRunAndNodeAndReturnsUsedLevels` | pinned |
| `/api/play/help/use` | POST JSON `runId, nodeId, level, action=HELP, requestId` | `K60PlayExperienceContractTests.testHelpUseIsJSONPostWithLevelActionAndRequestID` | pinned (hint spend: request shape + reply, no switch changed) |
| `/api/play/help/skip` | POST JSON `runId, nodeId, requestId` | `K60PlayExperienceContractTests.testHelpSkipIsJSONPostWithRunNodeAndRequestIDAndKeepsRefusalReason` | pinned (4xx refusal keeps `reasonCode`) |
| `/api/play/tag/{tagId}/revoke` | POST, no body | `K60PlayExperienceContractTests.testTagRevokeIsPostWithoutBodyOnTagPathAndKeepsRevokedEcho` | pinned |
| `/api/play/orient/session/current` | GET `topicId, activityId` (c6 contract only) | `K60OrientSessionContractTests.testCurrentIsGetWithTopicAndActivityAndDecodesAllSessions` | pinned |
| `/api/play/orient/session/prepare` | POST form `idempotencyKey, topicId, activityId` | `K60OrientSessionContractTests.testPrepareIsFormPostWithScopeAndIdempotencyKeyAndDecodesPreparedView` | pinned |
| `/api/play/orient/session/start` | POST form `idempotencyKey, sessionId, ackConfigVersion` | `K60OrientSessionContractTests.testStartIsFormPostWithSessionAckVersionAndKeyAndDecodesRunningView` | pinned |
| `/api/play/orient/session/abandon` | POST form `idempotencyKey, sessionId` | `K60OrientSessionContractTests.testAbandonIsFormPostWithSessionAndKeyAndDecodesAbandonedView` | pinned |
| `/api/play/orient/session/task/{taskId}/result` | POST form `idempotencyKey, sessionId` (+ `alternativeTaskType`) | `K60OrientSessionContractTests.testTaskResultIsFormPostOnTaskPathAndDecodesTaskReceipt` | pinned |
| `/api/play/orient/session/receipt` | GET `sessionId, idempotencyKey` (after a scoped view read) | `K60OrientSessionContractTests.testReceiptReadsViewThenGetsReceiptWithSessionAndKey` | pinned |

No Core model change: every field the play page reads from these replies is already decoded. Switches unchanged; the services stay dormant unless the host enables the capability.

## Slice 19 (11-29): preference + preference tags, journey record reads + ask + opening + thought sync, post-game reads, ticket seats, 23 paths

| path | method / params | test | status |
|---|---|---|---|
| `/api/play/preference/{nodeId}` | GET scope (`activityId` or `topicId`), node in path | `K60PlayPreferenceContractTests.testPreferenceIsGetOnNodePathWithScopeAndDecodesStepsAndInheritedTags` | pinned |
| `/api/play/preference/{nodeId}/submit` | POST JSON scope + `choices` (+ `routeActionId, expectedRouteVersion`; or `reuseTagCode`) | `K60PlayPreferenceContractTests.testPreferenceSubmitIsJSONPostWithScopeChoicesAndRouteAdvanceAndDecodesEvaluation`, `…testPreferenceSubmitWithReusedTagSendsReuseCodeAndNoChoices` | pinned (tiebreak reply too) |
| `/api/play/tag/{tagId}/confirm` | POST, no body | `K60PlayPreferenceContractTests.testTagConfirmIsPostWithoutBodyOnTagPathAndRequiresConfirmedStatus` | pinned |
| `/api/play/tag/{tagId}/correct` | POST JSON `tagValue` | `K60PlayPreferenceContractTests.testTagCorrectIsJSONPostWithTagValueOnTagPathAndKeepsCorrectedValue` | pinned |
| `/api/play/journey/casebook` | GET `topicId, activityId` | `K60JourneyNarrativeContractTests.testCasebookIsGetWithTopicAndActivityAndDecodesFactsRelationsAndLog` | pinned |
| `/api/play/journey/backpack` | GET `topicId, activityId` (0 for a topic run) | `K60JourneyNarrativeContractTests.testBackpackIsGetWithExplicitZeroActivityForTopicRunAndDecodesNodes` | pinned |
| `/api/play/journey/stage-end` | GET `topicId, activityId, chapterId` | `K60JourneyNarrativeContractTests.testStageEndIsGetWithChapterIDAndDecodesChangedOpenAndStats` | pinned |
| `/api/play/journey/ending` | GET `topicId, activityId` | `K60JourneyNarrativeContractTests.testEndingIsGetWithScopeAndDecodesSummaryEpiloguesBadgeAndArchive` | pinned |
| `/api/play/journey/ask` | POST JSON `topicId, activityId, nodeId, questionId` | `K60JourneyNarrativeContractTests.testAskIsJSONPostWithScopeNodeAndQuestionAndDecodesReceipt` | pinned (dormant: `asksEnabled` off in Release) |
| `/api/play/journey/opening/complete` | POST JSON scope + `topicId, chapterId, expectedVersion` | `K60JourneyNarrativeContractTests.testOpeningCompleteIsJSONPostWithScopeChapterAndExpectedVersion` | pinned (dormant: `.journeyOpening` in no production set) |
| `/api/play/journey/thought/sync` | POST JSON `topicId` (+ `activityId`), `claim[]` | `K60JourneyNarrativeContractTests.testThoughtSyncIsJSONPostWithTopicAndClaimsAndDecodesNewerRouteState` | pinned |
| `/api/play/player-journey/report` | GET `activityId, topicId, runId` (empty / 0 dropped) | `K60SeatInvitationContractTests.testReportIsGetWithRunScopeAndDecodesScoreRankAndNodes` | pinned |
| `/api/play/player-journey/memory` | GET `activityId, topicId, runId` (empty / 0 dropped) | `K60SeatInvitationContractTests.testMemoryIsGetWithTopicOnlyAndDecodesMomentsAndCompanions` | pinned |
| `/api/play/player-journey/choices` | GET `activityId, topicId` | `K60SeatInvitationContractTests.testChoicesIsGetWithActivityAndTopicAndKeepsTeamCapacity` | pinned |
| `/api/play/player-journey/seats` | GET `registrationId` | `K60SeatInvitationContractTests.testSeatsIsGetWithRegistrationIDAndKeepsSeatRowsAndTransferFlags` | pinned |
| `/api/play/seat-invitations` | GET `registrationId` (PWave seat list) | `K60SeatInvitationContractTests.testSeatInvitationListIsGetWithRegistrationIDAndDecodesSeatRows` | pinned |
| `/api/play/seat-invitations/{invitationId}` | GET, id in path, no query | `K60SeatInvitationContractTests.testSeatInvitationDetailIsGetOnInvitationPathWithoutQuery` | pinned |
| `/api/play/seat-invitations/invite` | POST JSON `registrationId, requestId` | `K60SeatInvitationContractTests.testSeatInviteIsJSONPostWithRegistrationAndRequestIDAndKeepsHold` | pinned (not a money write) |
| `/api/play/seat-invitations/claim` | POST JSON `token, requestId` | `K60SeatInvitationContractTests.testSeatClaimIsJSONPostWithTokenAndRequestID` | pinned |
| `/api/play/seat-invitations/{invitationId}/cancel` | POST JSON `requestId` | `K60SeatInvitationContractTests.testSeatCancelIsJSONPostOnInvitationPathWithRequestIDOnly` | pinned |
| `/api/play/seat-invitations/transfer-phone` | POST JSON `registrationId, seatNo` (numbers), `name, phone, requestId` | `K60SeatInvitationContractTests.testSeatTransferPhoneIsJSONPostWithNumericIDsNameNormalizedPhoneAndRequestID` | pinned (phone normalized from `+86 …`) |
| `/api/play/seat-invitations/claim-phone/{token}` | POST JSON `{}` | `K60SeatInvitationContractTests.testSeatClaimPhoneIsJSONPostWithEmptyObjectOnTokenPath` | pinned |
| `/api/play/seat-invitations/mine` | GET, no query | `K60SeatInvitationContractTests.testSeatMineIsGetWithoutQueryAndKeepsPendingPhoneInvites` | pinned |

No Core model change: the seats, report, memory and journey record pages read only fields these decoders already keep (seat rows are read raw by the App binding, as in the MP `journey-view.seatsView`). Switches unchanged. The four compile traps were checked by grep (no `await` in an assertion, no `hash`/`description`/`name` properties, no `[Any]` equality, no `"#` inside a `#"…"#` literal).

## Slice 20 (11-29): advanced game, theme records, character card, journey check D20, encounter/setup/contact, theme gameplay, growth play reads, cast run writes, 24 paths

| path | method / params | test | status |
|---|---|---|---|
| `/api/play/advanced/start` | POST JSON `activityId, topicId, nodeId` + `clientPlatform, supportedCapabilities(, clientVersion)` | `K60PlayAdvancedThemeContractTests.testAdvancedStartIsJSONPostWithScopeNodeAndClientCapabilitiesAndDecodesState` | pinned |
| `/api/play/advanced/state` | GET `sessionId` | `K60PlayAdvancedThemeContractTests.testAdvancedStateIsGetWithSessionIDOnly` | pinned |
| `/api/play/advanced/action` | POST JSON `sessionId, version, idempotencyKey, action, payload` | `K60PlayAdvancedThemeContractTests.testAdvancedActionIsJSONPostWithVersionIdempotencyKeyActionAndPayload` | pinned |
| `/api/play/advanced/receipt` | GET `sessionId, idempotencyKey` → `{sessionId, idempotencyKey, view}` | `K60PlayAdvancedThemeContractTests.testAdvancedReceiptIsGetWithSessionAndIdempotencyKeyAndHydratesView` | pinned |
| `/api/play/advanced/leaderboard` | GET `activityId, topicId, nodeId` | `K60PlayAdvancedThemeContractTests.testAdvancedLeaderboardIsGetWithActivityTopicNodeAndKeepsRankedRows` | pinned |
| `/api/play/theme/history` | GET `topicId, limit` (+ `beforeSessionId`) | `K60PlayAdvancedThemeContractTests.testThemeHistoryIsGetWithTopicLimitAndCursorAndDecodesRows` | pinned |
| `/api/play/theme/card` | GET `sessionId` | `K60PlayAdvancedThemeContractTests.testThemeCardIsGetWithSessionIDAndDecodesResultCard` | pinned |
| `/api/play/theme/state` | GET `topicId, sessionId` (replay facts) | `K60PlayAdvancedThemeContractTests.testThemeStateIsGetWithTopicAndSessionAndKeepsReplayFacts` | pinned |
| `/api/play/theme/replay` | POST JSON `sessionId` only | `K60PlayAdvancedThemeContractTests.testThemeReplayIsJSONPostWithSessionIDOnly` | pinned (not a payment) |
| `/api/play/character` | GET `topicId` | `K60PlayAdvancedThemeContractTests.testCharacterIsGetWithTopicIDAndDecodesAttributesAndEnvironment` | pinned |
| `/api/play/rpg/status` | GET `topicId, activityId` | `K60PlayAdvancedThemeContractTests.testRpgStatusIsGetWithTopicAndActivityAndOverlaysEnvironmentAndParty` | pinned |
| `/api/play/check/roll` | POST form-urlencoded `topicId, activityId, sessionId, nodeId, checkId` | `K60PlayRuntimeCheckContractTests.testCheckRollIsFormPostWithScopeNodeAndCheckAndDecodesReceipt` | pinned |
| `/api/play/check/reroll` | POST form-urlencoded, same five fields | `K60PlayRuntimeCheckContractTests.testCheckRerollIsFormPostWithSameFieldsAndKeepsRerolledFlag` | pinned |
| `/api/play/check/settle` | POST form-urlencoded, same five fields | `K60PlayRuntimeCheckContractTests.testCheckSettleIsFormPostAndShowsSettlementText` | pinned |
| `/api/play/check/receipt` | GET `sessionId, nodeId, checkId, action` | `K60PlayRuntimeCheckContractTests.testCheckReceiptIsGetWithSessionNodeCheckAndOriginalAction` | pinned (clears the kept pending write) |
| `/api/play/encounter` | GET `topicId, nodeId` | `K60PlayRuntimeCheckContractTests.testEncounterIsGetWithTopicAndNodeAndDecodesCheckProblem` | pinned |
| `/api/play/setup` | GET `topicId` | `K60PlayRuntimeCheckContractTests.testSetupIsGetWithTopicIDAndDecodesPrepItemsAndWindow` | pinned |
| `/api/play/contact` | GET `topicId, nodeId` (or `activityId`) | `K60PlayRuntimeCheckContractTests.testContactIsGetWithTopicAndNodeAndDecodesHostPhone` | pinned |
| `/api/play/theme/gameplay-action` | POST JSON `sessionId, expectedVersion, actionId, operation, contentId` + MP selections | `K60PlayRuntimeCheckContractTests.testThemeGameplayActionIsJSONPostWithSessionVersionActionOperationAndContent` | pinned (`price` dropped) |
| `/api/play/theme/gameplay-preview` | POST JSON `sessionId, expectedVersion, operation, contentId` | `K60PlayRuntimeCheckContractTests.testThemeGameplayPreviewIsJSONPostWithSessionVersionOperationAndContentAndDecodesPack` | pinned |
| `/api/play/growth` | POST JSON `{}` | `K60PlayGrowthCastContractTests.testGrowthIsJSONPostWithEmptyObjectAndDecodesPlayProgress` | pinned |
| `/api/play/my-completed` | POST JSON `{}` | `K60PlayGrowthCastContractTests.testMyCompletedIsJSONPostWithEmptyObjectAndDecodesActivities` | pinned |
| `/api/play/run/profile` | POST JSON `runId, name` (+ `identityKey`) | `K60PlayGrowthCastContractTests.testRunProfileIsJSONPostWithRunNameAndIdentityKey`, `…testRunProfileWithoutNameSendsStoryFallbackAndNoIdentityKey` | pinned (cast gates stay off in production) |
| `/api/play/run/branch` | POST JSON `runId, chapterId, blockKey, optionIndex` | `K60PlayGrowthCastContractTests.testRunBranchIsJSONPostWithRunChapterBlockAndOptionAndAdoptsServerPick` | pinned |

No Core model change: the theme-records card, character card, check receipt and growth decoders already keep every field the MP pages read (`theme-records`, `character-card`, `journey-check-recovery.js`, `growthcenter/index`). Switches unchanged. Compile traps checked by grep (no `await` in an assertion, no `hash`/`description`/`name` properties, no `[Any]` equality, no `"#` inside a `#"…"#` literal); every Core signature called was read in the declaring file.

## Slice 21 (11-29): basic play proofs (route + store day), door scan entry, shared/advanced help, time window, support matrix, run feedback, sensor result, paused-run save/clear, topic detail read, 15 paths

| path | method / params | test | status |
|---|---|---|---|
| `/api/play/answer` | POST multipart `topicId\|activityId, nodeId, answer, routeActionId, expectedRouteVersion, routeSessionId` (after GET `api/play/action-context`) | `K60PlayProofContractTests.testRouteAnswerIsMultipartPostWithScopeNodeAnswerAndRunIdentityAndDecodesReceipt`, `…testStoreDayAnswerIsMultipartPostWithTrimmedAnswerAndRunIdentity` | pinned (decodes `nodeId, firstTime, done, total, completed, xp, puzzleScore`) |
| `/api/play/checkin` | POST multipart scope + `nodeId, code` (trimmed) + run identity | `K60PlayProofContractTests.testStoreDayCheckinIsMultipartPostWithNodeAndTrimmedCodeAndDecodesArrival` | pinned (offline harness seam; store-day proof gates unchanged) |
| `/api/play/photo` | POST multipart scope + `nodeId, picUrl` (https only) + run identity | `K60PlayProofContractTests.testStoreDayPhotoIsMultipartPostWithNodeAndHTTPSPictureURL` | pinned |
| `/api/play/arrive` | POST multipart scope + `nodeId, longitude, latitude(, accuracy)` + run identity | `K60PlayProofContractTests.testStoreDayArriveIsMultipartPostWithNodeCoordinatesAndAccuracy`, `…testStoreDayArriveTooFarDecodesDistanceAndRelocateRetry` | pinned (`ARRIVE_TOO_FAR` → `tooFar(meters:)` + 重新定位) |
| `/api/play/scan-entry` | POST multipart `code` only (32-hex scene) | `K60PlayRuntimeExtrasContractTests.testScanEntryIsMultipartPostWithCodeOnlyAndDecodesDestination` | pinned (decodes `action, topicId, activityId, nodeId` → destination; scan switch default off) |
| `/api/play/help/shared` | POST JSON `activityId, gameSessionId, nodeId, runtimeInstance, authorityEpoch, capabilities, operation(, requestId, level)` | `K60PlayRuntimeExtrasContractTests.testSharedHelpUseIsJSONPostWithTeamRuntimeOperationLevelAndRequestID`, `…testSharedHelpViewSendsNoRequestIDOrLevel` | pinned (points are server-charged; nothing bought client-side) |
| `/api/play/help/advanced/receipt` | GET `sessionId, nodeId` | `K60PlayRuntimeExtrasContractTests.testAdvancedHelpReceiptIsGetWithSessionAndNodeAndDecodesScoreBreakdown` | pinned (decodes `scoreState, baseScore, bonus, bonusSource, helpDeduction, skipDeduction, netScore, pointsCharged, skipped, assisted, levels`) |
| `/api/play/advanced/time-window` | GET `activityId, topicId, nodeId` | `K60PlayRuntimeExtrasContractTests.testTimeWindowIsGetWithActivityTopicNodeAndDecodesServerClockWindow` | pinned (decodes `timeZone, serverNow, openNow, nextOpenAt, nextCloseAt, windowVersion`; reminders gate default off) |
| `/api/play/theme/support-matrix` | GET, no query/body | `K60PlayRuntimeExtrasContractTests.testSupportMatrixIsBareGetAndDecodesTypesAddonsAndConstraints` | pinned (dedicated author-input grant) |
| `/api/play/feedback/submit` | POST JSON `runId, nodeId, category, content, requestId` | `K60PlayRuntimeExtrasContractTests.testRunFeedbackIsJSONPostWithRunNodeCategoryContentRequestIDAndDecodesReceipt` | pinned (decodes `feedbackId, runId, nodeId, category, contentRevisionId, replayed`) |
| `/api/play/sensor-result` | POST JSON `topicId\|activityId, nodeId, sensorType, payload, routeActionId, expectedRouteVersion` | `K60PlayRuntimeExtrasContractTests.testSensorResultIsJSONPostWithScopeNodeTypePayloadAndRouteAdvance` | pinned (recovery-recording transport; durable dispatch unchanged) |
| `/api/play/run-session/save` | POST form-urlencoded `elapsedSeconds, savedAt, activityId\|topicId` | `K60PlayRuntimeExtrasContractTests.testRunSessionSaveIsFormPostWithElapsedSavedAtAndOneScope` | pinned (`PlayRunSessionSave`) |
| `/api/play/run-session/clear` | POST form-urlencoded `savedAt, activityId\|topicId` | `K60PlayRuntimeExtrasContractTests.testRunSessionClearIsFormPostWithSavedAtAndOneScope` | pinned (`PlayRunSessionClear`) |
| `/api/topic/info-to-user` | POST multipart `id` only | `K60TopicDetailReadContractTests.testInfoToUserIsMultipartPostWithIDOnlyAndDecodesTopicPageFields` | pinned (decodes the `pages/topic/index` fields: name, description, subtitle, cover, categories, club, publishMode, rating, time, dates, mileage, counts, venue, medal, chapters, sign-up, owner) |

No Core model change: every field the fixtures carry (and the MP pages read) was already decoded. Switches unchanged. Compile traps checked by grep (no `await` inside an assertion, no `hash`/`description`/`name` properties, no `[Any]` equality, no `"#` inside a `#"…"#` literal, every `throws` init/helper called with `try`); every Core signature was read in its declaring file.

## Slice 22 (11-29): topic author and host operations (chapter recruit/finish, my-project toggle/delete, report, host answer sheet, edit-detail, publish-check/status, cancel shape), cast voice, 12 paths

| path | method / params | test | status |
|---|---|---|---|
| `/api/topic/chapter/recruit` | POST multipart `chapterId, enabled (0\|1), scope ("")` | `K60TopicAuthorOpsContractTests.testChapterRecruitIsMultipartPostWithChapterEnabledAndEmptyScope` | pinned (`ClubGovernanceService.dispatch`; envelope-only reply) |
| `/api/topic/chapter/finish` | POST multipart `chapterId, scope ("")` | `K60TopicAuthorOpsContractTests.testChapterFinishIsMultipartPostWithChapterAndEmptyScopeOnly` | pinned (non-empty scope refused) |
| `/api/topic/update_user_status` | POST multipart `id, scope, expectedUserStatus` | `K60TopicAuthorOpsContractTests.testUpdateUserStatusIsMultipartPostWithIDScopeAndExpectedUserStatus` | pinned (`MyProjectHTTPMutator`, MP myproject toggle) |
| `/api/topic/delete` | POST multipart `id, scope` | `K60TopicAuthorOpsContractTests.testTopicDeleteIsMultipartPostWithIDAndScopeAndSurfacesServerRefusal` | pinned (confirm step; trimmed server msg kept) |
| `/api/topic/report` | POST multipart `id, reason` (trimmed label) | `K60TopicAuthorOpsContractTests.testTopicReportIsMultipartPostWithIDAndReasonLabelAndKeepsServerMessage` | pinned (`UGCContentSafetyHTTPService`) |
| `/api/topic/host-node-answer` | POST JSON `topicId, nodeId, scope` | `K60TopicAuthorOpsContractTests.testHostNodeAnswerIsJSONPostWithTopicNodeAndScopeAndDecodesTheAnswerSheet` | pinned + **Core fix**: `ClubHostNodeAnswer` now keeps `hints` and `feedbackText` (MP `pages/club/topic-story` shows `answer.hints`, `answer.feedbackText`; additive optional fields) |
| `/api/topic/edit-detail` | POST multipart `id, scope` | `K60TopicAuthorOpsContractTests.testEditDetailIsMultipartPostWithIDAndScopeAndDecodesTheOwnerDraft` | pinned (`ProjectEditHTTPService.readOriginalAuthorDetail`; topic, scope, name, product, chapters, stops, tickets) |
| `/api/topic/publish-check` | GET `topicId, scope` | `K60TopicAuthorOpsContractTests.testPublishCheckIsGetWithTopicAndScopeAndDecodesLocatedIssues` | pinned (`level, code, message, nodeId, chapterId, chapterTitle, nodeName, field, source`) |
| `/api/topic/publish-status` | GET `topicId, scope` | `K60TopicAuthorOpsContractTests.testPublishStatusIsGetWithTopicAndScopeAndDecodesTheFiveFacts` | pinned (draft / review / visibility / sale / playable → headline `live`) |
| `/api/topic/cancel` | POST multipart `id, reason(, scope, cancellationEpoch)` | `K60TopicAuthorOpsContractTests.testTopicCancelRequestShapeIsIDReasonScopeAndPreviewEpoch` | request shape only (refunding write; nothing sent, switches unchanged) |
| `/api/topic/cast/voice` | GET `topicId, chapterId, blockKey(, runId)` | `K60PlayGrowthCastContractTests.testCastVoiceIsGetWithTopicChapterBlockAndRunAndDecodesHTTPSURL`, `…testCastVoiceWithoutRunSendsNoRunIDAndPlainHTTPIsNoVoice` | pinned (non-https url = no voice; cast gate default off in production) |
| `/api/topic/info-to-merchant`, `/api/topic/merchant-recruitment-chapters` | POST form `id` | — | deferred-merchant (`MerchantContentService`) |

Core model change: `ClubHostNodeAnswer` gained optional `hints: [String]?` and `feedbackText: String?` (init defaults nil; the one app caller is unaffected). Switches unchanged. Compile traps checked: no `await` inside an assertion, no `hash`/`description`/`name` properties, no `[Any]` equality, no `try` to the right of `?:` or inside a parenthesised operand, no `"#` inside a `#"…"#` literal; every Core signature (`ClubGovernanceService(offlineConfiguration:offlineTransport:risks:)`, `MyProjectHTTPMutator`, `UGCContentSafetyHTTPService.submitReport`, `ClubRemainingGapClient.fetchHostNodeAnswer`, `ProjectEditHTTPService` reads, `PublisherCancelFields.cancel`) was read in its declaring file.

## Slice 23 (11-29): US Stripe pay request shapes, player verify codes + seat receipt, topic create/update writers and the paired edit request, 11 paths

| path | method / params | test | status |
|---|---|---|---|
| `/api/pay/stripe/intent` | POST form-urlencoded `id` only | `K60StripePayContractTests.testStripeIntentIsFormPostWithIDOnlyAndDecodesCentsRequestShape` | request shape only (closed switch throws; decodes `paymentIntentId, registrationId, amount` (cents), `currency` (USD only), `status, checkoutAvailable`) |
| `/api/pay/stripe/applepay` | POST form-urlencoded `id, paymentData, transactionIdentifier, paymentNetwork, paymentMethodDisplayName` (never `tokenId`) | `K60StripePayContractTests.testStripeApplePayIsFormPostWithIDAndRawPassKitTokenAndNeverTokenIDRequestShape` | request shape only (decodes `status, paymentStatus, registrationStatus`) |
| `/api/pay/stripe/checkout` | POST form-urlencoded `id` only | `K60StripePayContractTests.testStripeCheckoutIsFormPostWithIDOnlyAndDecodesStripeHostedURLRequestShape` | request shape only (decodes `checkoutUrl` on `checkout.stripe.com` only, `amount`) |
| `/api/verify/dyncode/issue` | POST multipart `registrationId` only | `K60VerifyContractTests.testDyncodeIssueIsMultipartPostWithRegistrationIDOnlyAndDecodesSignedTicketCode` | pinned (`VerificationCodeHTTPService`; decodes `code, expiresAt, ttlMs, type`, code bound to the target) |
| `/api/verify/citynode/issue` | POST multipart `poiId` only | `K60VerifyContractTests.testCitynodeIssueIsMultipartPostWithPoiIDOnlyAndDecodesOwnerBoundVoucher` | pinned (decodes `code, expiresAt, ttlMs, type, poiId`; another account's code refused) |
| `/api/verify/seat/receipt` | POST form-urlencoded `activityId, registrationId, seatNo` | `K60VerifyContractTests.testSeatReceiptIsFormPostWithOriginalSeatAndOnlyAReplayedReceiptSettles` | pinned (`PlayerGapService.seatReceipt`; only a matching `replayed:true` receipt settles the seat) |
| `/api/topic/create` | POST JSON draft body (`name, chapters, tickets, scope`…; no `id, requestId, xpBudget`) | `K60TopicWriteContractTests.testTopicCreateIsJSONPostWithTheDraftBodyAndDecodesTheNewTopicID` | pinned (MP-first original route after `api/publish/home`; scalar `data` = new topic id) |
| `/api/topic/v2/create` | POST JSON story body (`publishMode=pro`, chapters with `schemaVersion` + `blocks`) | `K60TopicWriteContractTests.testTopicV2CreateIsJSONPostWithStoryChaptersAndDecodesTheBundleAcknowledgment` | pinned (decodes `topicId, auditTaskId, reviewState, published, bundledTemplateIds, commercialAwaitingReview, reviewPassed, publicVisible, contentRevisionNo`) |
| `/api/topic/update` | POST JSON body with `id` after a fresh `api/topic/edit-detail` read | `K60TopicWriteContractTests.testTopicUpdateIsJSONPostWithTopicIDAfterFreshReadbackAndAcknowledgesTheSameTopic` | pinned (full chapter and ticket replacement; ack keeps topic 71) |
| `/api/topic/edit-requests/submit` | POST JSON `protocolVersion, requestId, originalPath, payloadSHA256, payloadBase64Chunks` | `K60TopicWriteContractTests.testEditRequestSubmitWrapsTheOriginalBodyAndReadReturnsTheCommittedReceipt` | pinned (wraps `api/topic/v2/create`; committed receipt with the bundle) |
| `/api/topic/edit-requests/read` | POST JSON `protocolVersion, requestId, originalPath, payloadSHA256, scope` (no payload) | same test | pinned (receipt read of the original request; never resends) |
| `/api/verify/groupcode/issue` | Core sends JSON `{"activityId":…}` | — | **flagged, not pinned** (see below) |
| `/api/verify/groupcode/redeem`, `/api/verify/citynode/redeem` | merchant redemption | — | deferred-merchant |
| `/api/pay/create`, `/api/topic/detail` | — | — | catalog only (`/api/pay/create` = virtual goods, Release switch off; `/api/topic/detail` is the catalog alias of `info-to-user`, pinned in slice 21) |

No Core model change: every field in these fixtures was already decoded. Switches unchanged (Stripe tests open the payment switch only through `ReleaseMoneyWriteSwitch.testDerivation` and restore it in `defer`; nothing is sent). Compile traps checked: no `await` inside an assertion, no `hash`/`description`/`name` properties, no `[Any]` equality (counts and casts only), every throwing init (`APIConfiguration`, `StripeIntentRequest`, `ProjectEditSession`, `ProjectEditCredentials`, `ProjectEditDraftIdentity`, `OperationEndpointApproval`) called with `try`; signatures read in `StripePayContracts.swift`, `VerificationCodePresentation.swift`, `PlayerParityBRoutes.swift`, `ProjectEditHTTPService.swift`, `ProjectEditLocalStore.swift`, `ProjectEditRequestContract.swift`.

**For mp-club / coordinator: `api/verify/groupcode/issue` body encoding.** `ClubGovernanceService.request` sends `issueGroupCode` as JSON (`form` is true only for chapter recruit/finish), in both the offline and the production factory path. The MP (`pages/club/group-code/index.js:103` via `utils/transport/request-client.js:141`, POST without header → `application/x-www-form-urlencoded`) sends `activityId` as a form field, and `Core/Adapt3GroupCodeIssueAdapter.swift` records that `ApiVerifyController` binds `Long activityId` as a plain request parameter and answers 参数缺失 to a JSON body. If that is still true on the backend, the native 团核销码 never issues. Not pinned here (pinning would lock the JSON shape in); the fix is a one-line Core change (add `.issueGroupCode` to the form set in `ClubGovernanceService.dispatch` and `ClubGovernanceProductionFactory.service`) that needs the owner of the club lane to confirm against the backend.

## Slice 24 (11-29): support ticket reads, versioned attribute-author + module preflight, topic v2 update, catalog pins for play checks and legacy workshop v1, merchant rows, 24 paths

After this slice every p–z `api/` literal in `Core/` has a row in a `k60-contracts*-r3.md` receipt (re-enumerated on `ui/combined-r7` @ `1748c70aa`: 24 were left, all below).

| path | method / params | test | status |
|---|---|---|---|
| `/api/support/tickets/list` | POST JSON `cursor` only (no query, `no-store`) | `K60SupportTicketContractTests.testTicketListIsJSONPostWithCursorOnlyAndDecodesTicketRows`, `testTicketListNextPageSendsTheCursorFromThePreviousPage` | pinned (`SupportTicketReadReader.history`; decodes `ticket_no, requester_role, category, subject, status, version, sla_state, sla_resolve_due_at, create_time, related_reference`, page `has_more, next_cursor`). Was listed as "catalog only"; the r463 reader is the Core sender |
| `/api/support/tickets/detail` | POST JSON `ticket_no, cursor`; timeline adds `event_cursor` (cursor 0) | `K60SupportTicketContractTests.testTicketDetailIsJSONPostWithTicketNoAndCursorAndDecodesMessages`, `testTicketTimelineIsTheDetailRouteWithEventCursorAndDecodesEvents` | pinned (messages `id, sender_type, content, content_type, create_time, attachments`; events `id, event_type, actor_type, result_state, historical_status, historical_version, message_id`) |
| `/api/topic/attribute-author` | GET `topicId, scope, expectedConfigVersion` (list); GET `topicId, scope` (CURRENT inspection); POST JSON `topicId, expectedConfigVersion, scope, keys` + `X-Attribute-Request-{Protocol,Id,SHA256}`, `X-Attribute-Session-Epoch`; DELETE query `+ key`, no body | `K60TopicAttributeAuthorContractTests.testDefinitionsListIsGetWithTopicScopeAndExpectedVersionAndDecodesDefinitionRows`, `testCurrentInspectionIsGetWithoutExpectedVersionAndAdoptsTheServerVersion`, `testSaveIsJSONPostWithRequestHeadersAndDecodesTheCommittedReceipt`, `testDeleteIsDeleteWithKeyAndExpectedVersionInTheQueryAndNoBody` | pinned (versioned candidate, dormant in production: no approval issued; decodes row `stateKey, keyType, scope, label, initialValue, minValue, maxValue, display, visible, persistScope`, committed receipt at `configVersion` 5) |
| `/api/topic/attribute-author/references` | GET `topicId, scope, expectedConfigVersion, key` | `K60TopicAttributeAuthorContractTests.testReferencesIsGetWithKeyAndExpectedVersionAndDecodesPositions` | pinned (`stateKey, positions[]`; delete stays blocked while the integration is incomplete) |
| `/api/topic/attribute-author/validate` | POST JSON `topicId, expectedConfigVersion, scope, keys` (same body as the save) | `K60TopicAttributeAuthorContractTests.testValidateIsJSONPostWithVersionedKeysAndDecodesTargetAndWarnings` | pinned (decodes `definitions[]` target and `warnings[{code, path, message}]`) |
| `/api/topic/attribute-author/request` | GET `topicId, expectedConfigVersion, scope, requestId, protocolVersion, sessionEpoch, method, payloadSHA256` | `K60TopicAttributeAuthorContractTests.testOriginalRequestReadIsGetWithTheEightReceiptFieldsAndConfirmsTheCommit` | pinned (receipt read of the original write; never resends it) |
| `/api/topic/module-preflight` | GET `topicId, scope, expectedConfigVersion` | `K60TopicAttributeAuthorContractTests.testModulePreflightIsGetWithTopicScopeAndVersionAndDecodesReadyAndIssues` | pinned (decodes `topicId, configVersion, ready, issues[level, code, message, field, nodeId]`) |
| `/api/topic/v2/update` | POST JSON whitelisted body (`name, subtitle, description, imgUrl, imgArr, categoryIds, scope, id`; no chapters/tickets) after a fresh `api/topic/edit-detail` | `K60TopicWriteContractTests.testTopicV2UpdateIsJSONPostWithWhitelistedBodyAfterFreshReadbackAndDecodesTheBundleAcknowledgment` | pinned (chapters already carry story blocks, so the whitelisted edit goes to v2; decodes `topicId, auditTaskId, reviewState, published, bundledTemplateIds, publicVisible, contentRevisionNo`) |
| `/api/play/check/bargain`, `/api/play/check/momentum`, `/api/play/check/rest` | wired in the China catalog; no native sender | `K60PlayContractTests.testCheckBargainMomentumRestAreWiredCatalogRoutesWithoutANativeSender` | catalog pin (not money, not forced off; `JourneyCheckAction` is roll/reroll/settle only) |
| `/api/workshop/purchased/list`, `/api/workshop/purchased/detail`, `/api/workshop/purchased/install`, `/api/workshop/purchased/installed-text/detail` | legacy v1 catalog keys | `K60WorkshopContractTests.testLegacyPurchasedV1PathsAreLiveCatalogKeysButTrueGapsWithoutAProductionMapping` | catalog pin (`liveInProduction` mark, RP-10 `trueGap` with no production mapping; the v2 senders are pinned in slice 4) |
| `/api/registration/merchant/list`, `/api/registration/merchant/info`, `/api/registration/merchant/select`, `/api/registration/merchant/create`, `/api/registration/merchant/update`, `/api/registration/merchant/cancel` | merchant content (`MerchantContentService`, `MerchantContentCommands`) | — | deferred-merchant |
| `/api/registration/scan_dynamic_code`, `/api/registration/scan_qr_code`, `/api/registration/scan_qr_code_chapter`, `/api/registration/scan_qr_code_station` | merchant redemption | — | deferred-merchant |

No Core model change: every field in these fixtures was already decoded. Switches unchanged; nothing sent to a real host. Compile traps checked: no `await` inside an assertion (every async call is assigned to a `let` first), no `hash`/`description`/`name` properties, no `[Any]` equality, every throwing call (`APIConfiguration`, `NativeAttributeAuthorBinding.init`, `PlayExperienceSession.init`, `SupportTicketReadApproval.init`, `NativeAttributeAuthorRequest.definitionsWrite/definitionDelete`, `ProjectEditDraftIdentity`) has `try`, no `"#` inside a `#"…"#` literal. Signatures read in `SupportTicketReadReader.swift`, `SupportTicketReadContracts.swift`, `RuntimeDependencyConfiguration.swift`, `NativeAttributeAuthorService.swift`, `NativeAttributeAuthorExtendedContract.swift`, `NativeAttributeAuthorChecks.swift`, `NativeAttributeAuthorRecovery.swift`, `ProjectEditHTTPService.swift`, `ProjectEditStoryContract.swift`, `ChinaReviewedRouteCapability.swift`, `RePoint10Routes.swift`.

## Slice 25 (11-29): depth pins for city-orientation answer/receipt, theme backpack action, video-bounty accrual, 4 paths

| path | method / params | test | status |
|---|---|---|---|
| `/api/play/city-orientation/answer` | POST sorted JSON `sessionId, nodeId, requestId, expectedVersion, answer`, no query, no cookies | `K60PlayDepthContractTests.testCityOrientationAnswerIsSortedJSONPostWithFiveFieldsAndDecodesReceipt` | pinned (`CityOrientationTaskRoute` accepts the built request as `.answer`; decodes `contract, sessionId, nodeId, requestId, configVersion, revision, outcome`, `response.msg/puzzleScore/xp/answerWrong`) |
| `/api/play/city-orientation/receipt` | GET `sessionId, nodeId, requestId` (in that order), no body | `K60PlayDepthContractTests.testCityOrientationReceiptIsBareGetWithSessionNodeRequestQueryAndDecodesOriginal`, `testCityOrientationReceiptPendingDecodesAsNoOriginalYet` | pinned (route parses as `.receiptRead`; `PENDING` decodes to nil) |
| `/api/play/theme/action` | POST sorted JSON `sessionId, expectedVersion, actionId (bag_…), operation=USE, contentId` (no `discardOwned`), no query | `K60PlayDepthContractTests.testThemeActionUseIsSortedJSONPostWithCommandFieldsAndDecodesNextVersion` | pinned (recording-transport seam; decodes facts `version, sessionID, topicID, activityID, status`, backpack `used, capacity, items[id, quantity, slotCost]`; journal cleared) |
| `/api/video-bounty/accrual` | write marker only (no Core sender) | `K60PlayDepthContractTests.testVideoBountyAccrualIsCashSensitiveAndNeverAutoReplayed` | catalog pin (cash-sensitive, never auto-replayed, also under `/prod-api/`) |

No Core model change and no switch changed. Compile traps checked: no `await` inside an assertion, no `hash`/`description`/`name` properties, every `APIConfiguration(baseURL:)` with `try`, no `[Any]` equality (dictionary values cast to `Int`/`String`), no raw-string JSON; signatures read in `CityOrientationTaskOriginalSource.swift`, `CityOrientationTaskOriginalTransport.swift`, `PlayThemeBackpackActions.swift`, `PlayThemeBackpackRecovery.swift`, `OfflineIdempotentWriteQueue.swift`.

## Not done yet (next runs)

- **Every p–z literal has a receipt row and the four depth items are pinned (slice 25).** Re-scan on 11-29 after merging `ui/combined-r7`: only bare prefixes remain unmatched (`api/pay`, `api/play/tag`, `api/workshop/owned`, …). Next runs re-scan for new literals only.
- **Re-scan 11-30 (after merging `ui/combined-r7` @ `c1a3890ab`):** 448 p–z literals in `Core/`; no `Core/` change since slice 25 (`1d28fb0b0`), so no new path. The 34 literals without an exact match are bare prefixes or the same paths with other placeholder names (all already have rows). Nothing to pin this run.
- **Re-scan 11-30 (after merging `ui/combined-r7` @ `fbdc2f827`):** the only `Core/` change since `c1a3890ab` is a comment in `QuestWidgetControlIntent.swift` (no `api/` literal touched), so no new p–z path. Nothing to pin this run.
- **Re-scan 11-30 (after merging `ui/combined-r7` @ `9c68ef743`):** `Core/` changes since `fbdc2f827` are `IMChatCardReport`/`IMExpandedContracts` (coupon-wallet card destination, no `api/` literal), `OwnerDraftBrowser` (display name from draft payload, no literal) and `MemberRound2Service.joinClub` (`api/club/...`, lane k60-contracts-c slice g–o). No new p–z path; nothing to pin this run.
- **Re-scan 11-30 (after merging `ui/combined-r7` @ `f7a25b543`):** `Core/` changes since `9c68ef743` are `OrderLifecycleTeamContext.teamStarted(nowMilliseconds:)` (MP order-detail team-start rule, no `api/` literal) and a `WP09AfterSaleFacts` copy string. No new p–z path; nothing to pin this run.
- **Flagged for mp-club / coordinator:** `api/verify/groupcode/issue` body encoding (JSON vs MP form), see slice 23.
- **Catalog only, no Core sender:** `api/play/achievements`, `api/play/journey/call`, `api/play/route-action`, `api/play/seat-invitations/claim-phone`, `api/topic/cover`, `api/topic/edit-requests/resume-post-processing`, `api/pay/create` (virtual goods, Release switch off), and the bare prefixes (`api/play`, `api/play/check`, `api/play/theme`, `api/team`, `api/team/{}`, `api/workshop/creator/*`).
- **Merchant:** `api/registration/merchant/*`, `api/registration/scan_*`, `api/verify/{groupcode,citynode}/redeem` stay deferred-merchant.
