# k60-contracts-c (round 3): API contract tests g–o, Core only

Lane `k60-contracts-c`, branch `mp/r3-k60-contracts-c` (from `origin/ui/combined-r7`). Wave K60-B, shared with `k60-contracts` (a–f) and `k60-contracts-d` (p–z). **Slice:** every `/api/` path whose first segment after `/api/` (or `/api/v1/`) starts with g–o. Only Core tests change; no app screen is touched.

**How paths are enumerated.** Every `"api/..."` / `"/api/..."` string literal in `Core/` whose first segment starts with g–o is compared with the literals in `Tests/CoreTests/` and with the rows of every `k60-contracts*-r3.md` receipt. On `ui/combined-r7` @ `180f01696` that left 229 g–o literals untested (concrete paths, `{}` templates, interpolations and merchant routes). A path counts as pinned when one test function names the literal path and checks the HTTP method, pins the query or body parameter names, and decodes a realistic fixture with the app's real model type.

**Rules kept.** Writes stay behind their switches; the tests open them explicitly (blacklist `settle` grant, device `enrollmentEnabled`/`revocationEnabled`) and also check that nothing is sent while they are closed. No money route is in this slice. Fixtures contain no secrets: hosts are `*.test`, tokens are dummy strings. Nothing was deployed, `main` was not touched. `swiftc` was not run (there is no compiler in the cloud). Argument labels and init orders were checked by hand against the Core declarations, and the four 11-29 03:10 traps were followed: no `await` inside `XCTAssert*`, no `hash`/`description`/`name` properties, `OperationEndpointApproval.init` called with `try`, no `[Any]` equality.

## Slice 1 (11-29): native blacklist, native device, native home return, member, join-request/invite, IM ordinary state: 27 paths

| path | method | test | status |
|---|---|---|---|
| `/api/native/blacklist/current` | GET `peer_id` | `K60NativeBlacklistContractTests.testCurrentIsGetWithPeerIDAndDecodesBlockRow` | pinned |
| `/api/native/blacklist/unblock` | POST `peer_id, expected_block_id, request_id` (+ `X-Audit-Log-Reason: SELF_CONFIRMED_UNBLOCK`) | `K60NativeBlacklistContractTests.testUnblockIsPostWithExactBodyAndDecodesAppliedReceipt` | pinned |
| `/api/native/blacklist/receipt` | GET `peer_id, expected_block_id, request_id` | `K60NativeBlacklistContractTests.testReceiptIsGetWithPeerBlockAndRequestIDAndDecodesRejection` | pinned |
| `/api/native/blacklist/settle` | POST `peer_id, expected_block_id, request_id` (+ `SELF_CONFIRMED_SETTLE`) | `K60NativeBlacklistContractTests.testSettleIsPostWithExactBodyOnlyWhenTheSettleGrantIsOpen` | pinned (not sent without the settle grant) |
| `/api/native/device/status` | GET `deviceKeyId` (optional) | `K60NativeDeviceContractTests.testStatusIsGetWithDeviceKeyIDAndDecodesState`, `testStatusWithoutKeySendsNoQueryAndDecodesUnenrolled` | pinned |
| `/api/native/device/enrollment-challenge` | POST `provider, deviceKeyId` | `K60NativeDeviceContractTests.testEnrollmentChallengeIsPostWithProviderAndKeyAndDecodesNonce` | pinned (enrollment switch) |
| `/api/native/device/enroll` | POST `provider, deviceKeyId, challengeId, attestationObject` | `K60NativeDeviceContractTests.testEnrollIsPostWithAttestationBodyAndDecodesActive` | pinned (enrollment switch) |
| `/api/native/device/revoke` | POST `provider, deviceKeyId` | `K60NativeDeviceContractTests.testRevokeIsPostWithProviderAndKeyAndDecodesRevoked`, `testWritesStayOffWithoutTheirSwitches` | pinned (revocation switch) |
| `/api/native/home/return` | prefix of the six routes | `K60NativeHomeReturnContractTests.testPolicyIsGetWithoutQueryAndDecodesLimits` (`NativeHomeReturnService.path`) | pinned (prefix) |
| `/api/native/home/return/policy` | GET (no query) | `K60NativeHomeReturnContractTests.testPolicyIsGetWithoutQueryAndDecodesLimits` | pinned |
| `/api/native/home/return/runs` | GET `beforeRunId` | `K60NativeHomeReturnContractTests.testRunsIsGetWithBeforeRunIDAndDecodesRunsAndCursor` | pinned |
| `/api/native/home/return/account` | GET `runId` | `K60NativeHomeReturnContractTests.testAccountIsGetWithRunIDAndDecodesResourceAccount` | pinned |
| `/api/native/home/return/verify` | POST `requestId, homeVersion, expectedAccountVersion, scopeType, scopeId, resourceType, policyVersion, latitude, longitude, datum, accuracyMeters, capturedAtMillis, challengeId` | `K60NativeHomeReturnContractTests.testVerifyIsPostWithExactBodyAndDecodesProof` | pinned |
| `/api/native/home/return/restore` | POST `requestId, proofId, homeVersion, expectedAccountVersion, scopeType, scopeId, resourceType` | `K60NativeHomeReturnContractTests.testRestoreIsPostWithExactBodyAndDecodesReceipt` | pinned |
| `/api/native/home/return/receipt` | GET `requestId` | `K60NativeHomeReturnContractTests.testReceiptIsGetWithRequestIDAndDecodesStoredRestore` | pinned |
| `/api/member/attributes` | GET (no query) | `K60MemberContractTests.testAttributesIsGetWithoutQueryAndDecodesRowsArchetypeAndTitles` | pinned |
| `/api/member/attributes/ledger` | GET `key, cursor` | `K60MemberContractTests.testLedgerIsGetWithKeyAndCursorAndDecodesEntries` | pinned |
| `/api/member/titles/equip` | POST `requestId, titleCode` | `K60MemberContractTests.testTitleEquipIsPostWithRequestIDAndTitleCodeAndDecodesEquipped` | pinned (points only) |
| `/api/join-request/approve` | POST `id, remark, request_id` | `K60JoinRequestContractTests.testApproveIsPostWithIDRemarkRequestIDAndDecodesApproved` | pinned |
| `/api/join-request/reject` | POST `id, reject_reason_code, reject_note, request_id` | `K60JoinRequestContractTests.testRejectIsPostWithReasonCodeNoteRequestIDAndDecodesRejected`, `testRejectWithOtherReasonAndNoNoteIsNotSent` | pinned |
| `/api/join-request/cancel` | POST `id, request_id` | `K60JoinRequestContractTests.testCancelIsPostWithIDAndRequestIDAndDecodesCancelled` | pinned |
| `/api/invite/revoke` | POST `invite_id, reason, request_id` | `K60JoinRequestContractTests.testInviteRevokeIsPostWithInviteReasonRequestIDAndDecodesStatus` | pinned |
| `/api/im/read-state` | GET `conversation_id` | `K60IMOrdinaryStateContractTests.testReadStateIsGetWithConversationIDAndDecodesUnread` | pinned |
| `/api/im/read-receipt` | GET `conversation_id, read_to, request_id` | `K60IMOrdinaryStateContractTests.testReadReceiptIsGetWithConversationReadToRequestIDAndDecodesOutcome` | pinned |
| `/api/im/mute-state` | GET `conversation_id` | `K60IMOrdinaryStateContractTests.testMuteStateIsGetWithConversationIDAndDecodesMuted` | pinned |
| `/api/im/mute-receipt` | GET `conversation_id, muted, request_id` | `K60IMOrdinaryStateContractTests.testMuteReceiptIsGetWithConversationMutedRequestIDAndDecodesOutcome` | pinned |
| `/api/im/route-share-source` | POST multipart `topic_id` | `K60IMOrdinaryStateContractTests.testRouteShareSourceIsPostFormWithTopicIDAndDecodesShareableRoute` | pinned |

Slice notes:
- Blacklist, device enrollment, home return and member attributes are native-only (no `docs/mp-pages/` counterpart). Field names come from the Core models and their transport policies.
- `pages/club/join-requests` in `docs/mp-pages/` calls `/api/club/join-request/approve|reject`, not `/api/join-request/*`. `ChannelAdmissionGovernanceClient` returns the raw `data` dictionary, so no decoder can drop a field the MP page shows. The tests pin the keys the admission validator reads (`id`, `status`, `join_state`, `invite_id`, `request_id`).
- No Core model change in this slice.

## Slice 2 (11-29, run 2): map, growth, official signup, object cards, member score, recap, order center, medal wall, blacklist list, channel read-through: 24 paths

| path | method | test | status |
|---|---|---|---|
| `/api/map/geocode` | POST form `address, region` | `K60MapContractTests.testGeocodeIsPostFormWithAddressAndRegionAndDecodesCoordinate` | pinned |
| `/api/map/place-search` | POST form `keyword, longitude, latitude` | `K60MapContractTests.testPlaceSearchIsPostFormWithKeywordAndCentreAndDecodesPlaces` | pinned |
| `/api/map/weather` | GET `lat, lng` (cell centre, never the exact position) | `K60MapContractTests.testWeatherIsGetWithCellCentreLatLngAndDecodesKindAndIntensity` | pinned |
| `/api/map/nearby` | POST multipart `longitude, latitude, radius, limit` | `K60MapContractTests.testNearbyAndReverseGeocodeArePostFormAndDecodeNodesAndCity` | pinned |
| `/api/map/reverse-geocode` | POST multipart `longitude, latitude` | `K60MapContractTests.testNearbyAndReverseGeocodeArePostFormAndDecodeNodesAndCity`, `testReverseGeocodeRateLimitDecodesReasonAndManualInput` | pinned |
| `/api/map/public-layers` | POST JSON (caller body passed through; `aggregatedQueryEnabled: true` not sent) | `K60MapContractTests.testPublicLayersIsPostJSONWithCallerBodyAndReturnsDataObject`, `testPublicLayersRefusesAggregatedQueryWithoutSending` | pinned |
| `/api/growth/center` | POST JSON `{}` | `K60GrowthContractTests.testCenterIsPostWithEmptyJSONBodyAndDecodesGrowthPointsBadgesMissions` | pinned |
| `/api/growth/leaderboard` | POST multipart `metric, period, limit` | `K60GrowthContractTests.testLeaderboardIsPostFormWithMetricPeriodLimitAndDecodesListAndMe`, `testLeaderboardWithAnotherMetricThanAskedIsRejected` | pinned |
| `/api/growth/leaderboard/anonymous` | POST urlencoded `limit, metric, period` | `K60GrowthContractTests.testAnonymousLeaderboardIsPostURLEncodedAndDecodesAnonymousRows` | pinned (contract `.anonymous`; route stays `.missing` in the capability map) |
| `/api/native/blacklist/list` | GET `cursor` | `K60NativeBlacklistContractTests.testListIsGetWithCursorAndDecodesItemsAndWriteFlag` | pinned |
| `/api/native/channels/read-through` | POST multipart `conversation_id, read_to` | `K60NativeChannelReadContractTests.testReadThroughIsPostFormWithConversationAndReadToAndDecodesReceipt` (+ mismatch, switch off) | pinned (read-receipt switch) |
| `/api/official/active-for-roam` | GET (no query) | `K60PlayerGapContractTests.testActiveForRoamIsGetWithoutQueryAndDecodesFirstTitleCountCover`, `testActiveForRoamWithOneEventCarriesItsID` | pinned |
| `/api/official/signup-command` | POST JSON `targetId, action, requestId` | `K60PlayerGapContractTests.testSignupCommandIsPostJSONWithTargetActionRequestIDAndDecodesApplied` | pinned (free signup, no payment) |
| `/api/official/signup-command/query` | POST JSON `requestId` | `K60PlayerGapContractTests.testSignupQueryIsPostJSONWithOnlyRequestIDAndDecodesSafetyRejection`, `testSignupReceiptForAnotherRequestIsNotAResult` | pinned |
| `/api/official/signup-command/cancel` | POST JSON `targetId, action, requestId` | `K60PlayerGapContractTests.testSignupCancelIsPostJSONWithFrozenCommandAndDecodesCancelled` | pinned |
| `/api/media/asset/attribution` | GET `reference` | `K60PlayerGapContractTests.testMediaAssetAttributionIsGetWithReferenceAndDecodesCreditLine` | pinned |
| `/api/object-card/rename` | POST urlencoded `id, title` | `K60PlayerGapContractTests.testObjectCardRenameIsPostFormWithIDAndTitleAndDecodesSavedTitle`, `testObjectCardRenameRefusalKeepsServerSentence` | pinned |
| `/api/object-card/list` | POST urlencoded `pageNum, pageSize=40, category` | `K60ObjectCardContractTests.testListIsPostFormWithPageCategoryAndDecodesCards`, `testListWithheldTotalIsNotAnEmptyAlbum` | pinned |
| `/api/member/reputation` | GET (no query) | `K60MemberScoreContractTests.testReputationIsGetWithoutQueryAndDecodesStatus` | pinned |
| `/api/orient/scoring/mine` | GET `pageNum, pageSize=50` (+`status`) | `K60MemberScoreContractTests.testScoringMineIsGetWithPageNumPageSizeStatusAndDecodesRows`, `testScoringMineAllFilterSendsNoStatus` | pinned |
| `/api/orient/scoring/session/{id}` | GET (no query) | `K60MemberScoreContractTests.testScoringSessionIsGetByIDAndDecodesOwnRecordAndExactTotal` | pinned |
| `/api/monthly-recap` | GET `month, kind, limit` (+`beforeId`) | `K60MonthlyRecapContractTests.testMonthlyRecapIsGetWithMonthKindLimitAndDecodesCountsAndItems`, `testMonthlyRecapContinuationSendsBeforeIDAndDecodesNextCursor`, `testFutureMonthIsNotSent` | pinned |
| `/api/order-center/detail` | POST urlencoded `outTradeNo` | `K60OrderCenterContractTests.testDetailIsPostFormWithOutTradeNoAndDecodesSummary` (+ malformed amount, disabled/bad link) | pinned (read only; status is the server's `statusText`) |
| `/api/medal/wall` | POST JSON `{}` | `K60MedalWallContractTests.testMedalWallIsPostWithEmptyJSONAndDecodesMedalRows`, `testMedalWallDenialKeepsIdentitiesAndMarksPartial` | pinned |
| `/api/npc/chat/delete` | — | — | no Core caller (audit constant only; nothing to drive) |

Slice notes:
- The a–f lane (`k60-contracts`) pinned 24 `api/im/*` paths in its slice 2 (`K60IMContractTests`), which are in this lane's g–o range. To avoid a collision, this run took no `api/im/*` path; the remaining `api/im/*` paths stay here and are not re-pinned where `k60-contracts-r3.md` already lists them.
- MP fields checked: growth center (`growthcenter/index`, badges `iconUrl`/`name`), leaderboard, badge wall (`获得时间` = `getTime`), monthly recap (`title`, `dateText`, weekly bars), appeal-mine (`topicId`, `sessionId`, `title`). Every field these pages show is decoded, so no Core model change in this slice.
- `/api/npc/chat/delete` has no Core caller (only the audit constant `NPCChatAndSceneAISafetyAudit.remoteChatDeleteRoute`), so there is no request to drive (row above).

## Slice 3 (11-29, run 3): invoice, login/logout, join-request submit, live-activity token: 24 paths

| path | method | test | status |
|---|---|---|---|
| `/api/invoice` | prefix (capability key) | covered by every `K60InvoiceContractTests` row below | pinned (prefix) |
| `/api/invoice/` | prefix of `InvoiceLaunchRoute.path` | covered by every `K60InvoiceContractTests` row below | pinned (prefix) |
| `/api/invoice/titles` | POST JSON `{}` | `K60InvoiceContractTests.testTitlesIsPostEmptyJSONAndDecodesMaskedTitles` | pinned |
| `/api/invoice/titles/save` | POST JSON `id?, titleType, titleName, taxNo?, isDefault` | `K60InvoiceContractTests.testSaveTitleIsPostJSONWithDraftFieldsAndDecodesTitle` | pinned (mutation switch) |
| `/api/invoice/titles/delete` | POST JSON `id` (data `null`) | `K60InvoiceContractTests.testDeleteTitleIsPostJSONWithIDAndAcceptsNullData` | pinned (mutation switch) |
| `/api/invoice/orders/eligible` | POST JSON `{}` | `K60InvoiceContractTests.testEligibleOrdersIsPostEmptyJSONAndDecodesIssuerAmountAndTitle` | pinned |
| `/api/invoice/apply` | POST JSON `requestId, titleId, orderIds` | `K60InvoiceContractTests.testApplyIsPostJSONWithRequestTitleOrderIDsOnlyAndDecodesApplication`, `testWritesAndReceiptReadsStayOffWithoutTheirSwitches` | pinned (mutation switch; no amount sent) |
| `/api/invoice/list` | POST JSON `{}` | `K60InvoiceContractTests.testListIsPostEmptyJSONAndDecodesSummaryWithIssuerAndReconciliation` | pinned |
| `/api/invoice/detail` | POST JSON `id` | `K60InvoiceContractTests.testDetailIsPostJSONWithIDAndDecodesEveryMPDetailField` | pinned |
| `/api/invoice/cancel` | POST JSON `id` | `K60InvoiceContractTests.testCancelIsPostJSONWithIDAndDecodesCancelled` | pinned (mutation switch) |
| `/api/invoice/request` | POST JSON `requestId` | `K60InvoiceContractTests.testOriginalRequestIsPostJSONWithOnlyRequestIDAndDecodesApplication`, `testOriginalRequestNotFoundIsAMissNotARollback` | pinned (original-receipt switch) |
| `/api/invoice/titles/save-request` | POST JSON flattened draft + `requestId` | `K60InvoiceContractTests.testSaveTitleRequestIsPostJSONWithFlattenedDraftAndRequestIDAndDecodesReceipt` | pinned (original-receipt switch) |
| `/api/invoice/titles/request` | POST JSON `requestId` | `K60InvoiceContractTests.testTitleRequestIsPostJSONWithOnlyRequestIDAndDecodesReceipt` | pinned |
| `/api/invoice/cancel-request` | POST JSON `requestId, id` (string) | `K60InvoiceContractTests.testCommandRoutesSendRequestIDAndStringTargetAndDecodeReceipt` | pinned (command-receipt switch) |
| `/api/invoice/titles/delete-request` | POST JSON `requestId, id` (string) | same test | pinned (command-receipt switch) |
| `/api/invoice/commands/request` | POST JSON `requestId` | same test | pinned (command-receipt switch) |
| `/api/login` | POST multipart `password, username` | `K60LoginContractTests.testPasswordLoginIsPostFormWithUsernamePasswordAndDecodesTokenAndAccount`, `testLoginWithoutTokenOrAccountIsMalformed` | pinned |
| `/api/login/phone` | POST multipart `code, phone` | `K60LoginContractTests.testPhoneLoginIsPostFormWithPhoneAndCodeAndDecodesTokenAndAccount` | pinned |
| `/api/login/apple` | POST multipart `identityToken` (+ `givenName`, `familyName`) | `K60LoginContractTests.testAppleLoginIsPostFormWithIdentityTokenAndNamePartsAndDecodesAccount`, `testAppleLoginWithoutNameSendsOnlyIdentityToken` | pinned |
| `/api/login/wechat/app` | POST multipart `code` | `K60LoginContractTests.testWeChatAppLoginIsPostFormWithCodeAndDecodesLinkedMiniProgram` | pinned |
| `/api/login/code` | POST urlencoded `code` (request builder only, `Cov3AMPContract`) | `K60LoginContractTests.testLoginCodeRequestIsPostURLEncodedWithOnlyCode` | pinned (no Core sender) |
| `/api/logout` | POST multipart (no fields) + raw `Authorization` | `K60LoginContractTests.testLogoutIsPostEmptyFormWithRawAuthorization` | pinned |
| `/api/join-request/submit` | POST JSON `guild_kind, guild_id, request_id` (+ `invite_id`, `message`) | `K60JoinRequestContractTests.testSubmitIsPostWithGuildKindIDRequestIDInviteMessageAndDecodesPending`, `testSubmitWithoutInviteOrMessageSendsOnlyKindIDRequestID` | pinned (non-China host; the China host maps club join to `api/club/join`) |
| `/api/live-activity/token` | POST JSON `scope, token?, attributesType, planKey?, activityId?, environment, bundleId, locale` | `K60LiveActivityContractTests.testActivityTokenIsPostJSONWithEveryFieldAndAcceptsCode200`, `testPushToStartOmitsPlanKeyAndEndedOmitsToken`, `testRejectedEnvelopeIsNotAcceptedAndSignedOutSendsNothing` | pinned |

Slice notes:
- **Core model fix (additive):** `InvoiceLaunchApplication` dropped two fields the MP shows. `subpackageMember/invoice-detail` renders `detail.issuerName` (开票单位) and the invoice list renders `issuerName · N 笔订单`. `utils/user-invoice.js` also reads `reconciliationStatus` (REQUIRED / NO_ISSUE_CONFIRMED / TAX_REVIEW_REQUIRED, the 退款核对中 notice). Both are now decoded as optional `issuerName` / `reconciliationStatus` (`Core/InvoiceLaunchContracts.swift`); validation is unchanged and older servers that omit them still decode. No app screen was touched; the invoice lane can show them.
- Invoice is not a money write (no amount, tax or payment is sent; amounts are server-owned). Writes still run only behind `mutationsEnabled` / `originalReceiptsEnabled` / `commandReceiptsEnabled`, which the tests open explicitly. One test checks that nothing is sent while they are closed.
- `api/onboarding/submit` was left for a later slice: it needs an `OperationEndpointApproval` plus a `RuntimeDependencyContext` harness.

## Slice 4 (11-29, run 4): game session, orient scoring/task/team/safety

| path | method | test | status |
|---|---|---|---|
| `/api/game/session/view` | GET `activityId, perspective` (CLUB and PLAYER) | `K60GameSessionContractTests.testDirectorViewIsGetWithActivityAndClubPerspectiveAndDecodesProjection`, `testTeamBackpackViewIsGetWithActivityAndPlayerPerspectiveAndDecodesSnapshot` | pinned |
| `/api/game/session/command` | POST JSON `activityId, nodeId, expectedRevision, requestId, action, payload` (+ `authorityEpoch` for team items) | `K60GameSessionContractTests.testDirectorCommandIsPostJSONWithExactBodyAndDecodesReceipt`, `testTeamItemCommandIsPostJSONWithAuthorityEpochAndDecodesReceipt` | pinned (`.directorCommands` / `.playerCommands`) |
| `/api/game/session/receipt` | GET `activityId, requestId` | `K60GameSessionContractTests.testDirectorReceiptIsGetWithActivityAndRequestIDAndDecodesOutcome` | pinned |
| `/api/game/session/recap/export` | GET `activityId` | `K60GameSessionContractTests.testRecapExportIsGetWithActivityAndDecodesNormalizedRecap` | pinned |
| `/api/game/session/shared/preview` | POST JSON `activityId, action, payload` | `K60GameSessionContractTests.testSharedPreviewIsPostJSONWithActivityActionPayloadAndDecodesPreview` | pinned (never a write) |
| `/api/game/session/shared/control` | GET `activityId` | `K60GameSessionContractTests.testSharedControlIsGetWithActivityAndDecodesControlSummary`, `testPlanFallbackStatusReadsSharedControlWithActivityAndDecodesEligibility` | pinned |
| `/api/game/session/shared/export` | GET `activityId` | `K60GameSessionContractTests.testSharedExportIsGetWithActivityAndDecodesExportSummary` | pinned |
| `/api/game/session/shared/export/anchor` | POST JSON `activityId` | `K60GameSessionContractTests.testSharedExportAnchorIsPostJSONWithActivityOnlyAndDecodesAnchor` | pinned |
| `/api/game/session/` | prefix (`PlayExperienceService` "view" read) | `K60GameSessionContractTests.testSharedPlanRequestBuildsGameSessionPrefixViewWithActivityAndPlayerPerspective` | pinned (prefix) |
| `/api/orient/safety/check` | POST JSON `topicId` (int); session variant `topicId, activityId` (strings) | `K60OrientTaskContractTests.testSafetyCheckGapIsPostJSONTopicIDAndDecodesAllowed`, `testSafetyCheckSessionIsPostJSONTopicActivityAndDecodesBlockers` | pinned |
| `/api/orient/scoring/appeal` | POST form `sessionId, entryId, nodeId, reason, idempotencyKey`; gap variant POST JSON `sessionId, nodeId, entryId, reason` | `K60OrientScoringContractTests.testAppealIsPostFormWithSessionEntryNodeReasonKeyAndDecodesRecord`, `testMemberGapAppealIsPostJSONWithSessionNodeEntryReason` | pinned (two shapes, see notes) |
| `/api/orient/scoring/dispute` | POST form `sessionId, reason, idempotencyKey` | `K60OrientScoringContractTests.testDisputeIsPostFormWithSessionReasonKeyAndDecodesRecord` | pinned |
| `/api/orient/scoring/receipt` | GET `kind, sessionId, idempotencyKey` | `K60OrientScoringContractTests.testReviewReceiptIsGetWithKindSessionKeyAndDecodesWrappedRecord`, `testSettlementWriterRecoverReadsSettleReceiptAfterSessionView` | pinned |
| `/api/orient/scoring/session/{}/sync` | POST form `sessionId, idempotencyKey` | `K60OrientScoringContractTests.testSyncIsPostFormWithSessionKeyAndDecodesSyncReceipt`, `testSettlementWriterSyncSendsItsLockedKeyAndConfirms` | pinned (`contract: .currentC6`) |
| `/api/orient/scoring/session/{}/settle` | POST form `sessionId, idempotencyKey` | `K60OrientScoringContractTests.testSettleIsPostFormWithSessionKeyAndDecodesSettlement`, `testSettlementWriterSettleConfirmsOnMatchingSession` | pinned (points/XP only, no money) |
| `/api/orient/scoring/session/{}/recovery` | POST form `kind` only | `K60OrientScoringContractTests.testRecoveryIsPostFormWithKindOnlyAndDecodesReviewRow`, `testSettlementWriterManualReviewSendsKindForUnkeyedRow` | pinned |
| `/api/orient/scoring/session/{}/leaderboard` | GET (no query) | `K60OrientScoringContractTests.testLeaderboardIsGetBySessionAndDecodesRowsAndMe` | pinned |
| `/api/orient/task/alternative` | POST JSON `topicId, taskId, alternativeTaskType, promptText, enabled, answer` | `K60OrientTaskContractTests.testAlternativeEditorSaveIsPostJSONWithTopicTaskTypePromptEnabledAnswer` | pinned |
| `/api/orient/task/alternative/receipt` | GET `topicId, activityId, taskId, playInstanceId, idempotencyKey` | `K60OrientTaskContractTests.testAlternativeReceiptIsGetWithScopeTaskInstanceKeyAfterSessionView` | pinned |
| `/api/orient/task/alternative/submit` | POST JSON `idempotencyKey, topicId, activityId, taskId, playInstanceId, alternativeTaskType, answer` (no `sessionId`) | `K60OrientTaskContractTests.testAlternativeSubmitIsPostJSONWithScopeTaskEvidenceKeyAndDecodesAttempt` | pinned |
| `/api/orient/task/state` | GET `topicId, activityId, taskId, playInstanceId` | `K60OrientTaskContractTests.testTaskStateIsGetWithScopeTaskInstanceAndDecodesAlternatives` | pinned |
| `/api/orient/team/detail` | GET `teamId` | `K60OrientTeamContractTests.testTeamDetailIsGetWithTeamIDAndDecodesBoard`, `testSessionTeamDetailIsGetWithTeamIDAndKeepsServerTeam` | pinned |
| `/api/orient/team/ranking` | GET `ownerType, ownerId` | `K60OrientTeamContractTests.testTeamRankingIsGetWithOwnerTypeOwnerIDAndDecodesRows`, `testSessionRankingMapsActivityScopeToOwnerTypeTwoAndDecodesRanks` | pinned |
| `/api/orient/team/lobby` | GET `ownerType, ownerId` | `K60OrientTeamContractTests.testTeamLobbyIsGetWithOwnerTypeOwnerIDAndDecodesTeams`, `testTeamLobbyByTopicScopeSendsOwnerTypeOne` | pinned |

Slice notes:
- Game session: `docs/port/` has no spec for these paths and `docs/mp-pages/` only lists `/api/game/session/merchant/entries` (merchant, deferred); no Core model change for game session.
- **Core model fix (additive):** `TeamOrientRankingRow` dropped `teamDoneCount`, which the MP `pages/team/detail` ranking list shows (`rank`, `title`, `teamDoneCount`; `docs/mp-pages/pages/team/detail/index.md`). It is now an optional trailing field filled by `TeamOrientBoardRules.decodeRanking` (`Core/TeamOrientBoard.swift`); validation unchanged, no screen touched.
- **For the journey/member lanes:** the scoring appeal is sent in two shapes today. `OrientSessionService` posts a form with `idempotencyKey`; `MemberGapService` posts JSON without a key and with `entryId` as a string. Both are pinned as-is; whoever owns the appeal sheet should decide whether the second one is intended.
- Orient writes run through `OrientSessionService` with its own `contract: .currentC6` switch; no money switch is touched. `PWaveReader` / `JourneyLoopSource` also send `team/detail` and `team/ranking` (already covered by `JourneyLoopSourceTests`).

## Slice 5 (11-29, run 5): official events/actions/organizer, personal location share, host tip: 32 paths

| path | method | test | status |
|---|---|---|---|
| `/api/official/events` | GET `city` (optional; no query and no `Authorization` for a guest) | `K60OfficialContractTests.testEventsIsGetWithCityAndDecodesListFieldsAndDropsIncompleteRows`, `testEventsWithoutCityOrTokenSendsNoQueryAndNoAuthorization` | pinned |
| `/api/official/events/{}` | GET (no query) | `K60OfficialContractTests.testDetailIsGetByIDAndDecodesSafetyNoticeParticipationAndLeaderboard`, `testEventStateFallsBackToMyPublishedForAV1RowAndDecodesControl` | pinned |
| `/api/official/events/{}/signup` | POST, no body | `K60OfficialContractTests.testSignupIsBodilessPostToEventAndIsAcknowledged` | pinned (free signup, adapter `enabled` opened in the test) |
| `/api/official/my-events` | GET (no query) | `K60OfficialContractTests.testMyEventsIsGetWithoutQueryAndDecodesSignedRows` | pinned |
| `/api/official/can-publish` | GET (no query) | `K60OfficialContractTests.testCanPublishIsGetWithoutQueryAndDecodesFlag`, `testCanPublishPermissionSentenceIsANormalNoPermissionState` | pinned |
| `/api/official/v2/party-inbox` | GET (no query) | `K60OfficialContractTests.testPartyInboxIsGetWithoutQueryAndDecodesRoleScopeCapacityAndWindow` | pinned |
| `/api/official/my-published` | GET (no query) | `K60OfficialContractTests.testMyPublishedIsGetWithoutQueryAndDecodesEventsAndBroadcastRowFacts`, `testEventStateFallsBackToMyPublishedForAV1RowAndDecodesControl` | pinned |
| `/api/official/broadcast/{}/stats` | GET (no query) | `K60OfficialContractTests.testBroadcastStatsIsGetByIDAndDecodesRecoverFlagAndDeliveryCounts` | pinned |
| `/api/official/publish` | POST JSON `title, subtitle, city, category, activityStart, activityEnd, settleTime, collectiveEnabled, collectiveMetric, collectiveThreshold, rewardJson` | `K60OfficialContractTests.testPublishIsPostJSONWithDraftFieldsAndDecodesEventID` | pinned (adapter `enabled` opened in the test) |
| `/api/official/broadcast` | POST JSON `eventId, title, audience, copyMode, contentJson, channels, city` | `K60OfficialContractTests.testBroadcastIsPostJSONWithAudienceChannelsCopyAndDecodesBroadcastID` | pinned |
| `/api/official/broadcast/{}/click` | POST, query `channel`, no body | `K60OfficialContractTests.testBroadcastClickIsPostWithChannelQueryOnly` | pinned |
| `/api/official/invites` | POST JSON `merchantIds`; GET `status` (tracking) | `K60OfficialContractTests.testInviteMerchantsIsPostJSONWithMerchantIDsAndDecodesInviteIDs`, `testInviteTrackingIsGetWithStatusAndKeepsScalarFacts`, `testActionWritesStayOffWhileTheAdapterIsDisabled` | pinned (both shapes) |
| `/api/official/v2/events` | prefix of `publish-check` | `K60OfficialContractTests.testPublishCheckIsGetUnderV2EventsAndDecodesBlockersAndRisks` | pinned (prefix) |
| `/api/official/v2/events/{}/publish-check` | GET (no query) | same test | pinned |
| `/api/official/command` | POST JSON pause/resume fields + `targetId` (string), `action`, `requestId` | `K60OfficialContractTests.testCommandSubmitIsPostJSONWithFieldsTargetActionRequestIDAndDecodesReceipt` | pinned (organizer `enabled` closure) |
| `/api/official/command/query` | POST JSON `requestId` only | `K60OfficialContractTests.testCommandQueryIsPostJSONWithOnlyRequestIDAndDecodesRejection` | pinned |
| `/api/official/command/cancel` | POST JSON frozen command (fields + `targetId, action, requestId`) | `K60OfficialContractTests.testCommandCancelIsPostJSONWithFrozenCommandAndAReceiptForAnotherRequestIsUnknown` | pinned |
| `/api/location-share/personal` | prefix of the routes below | every `K60LocationShareContractTests` row | pinned (prefix) |
| `/api/location-share/personal/context` | GET `recipientId` | `K60LocationShareContractTests.testContextIsGetWithRecipientIDAndDecodesEligibilityAndPolicyChoices`, `testContextForSelfIsNotSent` | pinned |
| `/api/location-share/personal/grants` | POST JSON `requestKey, recipientId, policyId, policyVersion, policyDigest, modeChoiceId, durationChoiceId, foregroundOnly, acknowledgedDisclosures` | `K60LocationShareContractTests.testCreateIsPostJSONToGrantsWithFrozenChoicesAndDecodesActiveReceipt`, `testCreateWithoutTheWriteApprovalIsNotSent` | pinned (write approval) |
| `/api/location-share/personal/requests/{}` | GET (no query) | `K60LocationShareContractTests.testRequestStatusIsGetByRequestKeyAndDecodesReceipt` | pinned |
| `/api/location-share/personal/requests/{}/revoke` | POST JSON `{}` | `K60LocationShareContractTests.testRevokeIsPostWithEmptyJSONAndDecodesRevokedReceipt` | pinned |
| `/api/location-share/personal/owned` | GET (no query) | `K60LocationShareContractTests.testOwnedIsGetWithoutQueryAndDecodesGrants` | pinned |
| `/api/location-share/personal/received` | GET (no query) | `K60LocationShareContractTests.testReceivedIsGetWithoutQueryAndDecodesSnapshotEntriesAndLeases` | pinned |
| `/api/location-share/personal/received/events` | GET `cursor` | `K60LocationShareContractTests.testReceivedEventsIsGetWithCursorAndDecodesKindsAndReset` | pinned |
| `/api/location-share/personal/grants/{}/observations` | POST JSON `sequence, observedAtMs, datum, latitude, longitude, foreground` | `K60LocationShareContractTests.testPublishIsPostJSONToGrantObservationsAndDecodesSequence` | pinned |
| `/api/host-tip/config/mine` | GET, no body | `K60HostTipContractTests.testConfigMineIsGetWithoutBodyAndDecodesClubConfigs` | pinned |
| `/api/host-tip/config` | POST JSON `clubId, enabled, minAmount, currency, channelFeeBearer` | `K60HostTipContractTests.testSaveConfigIsPostJSONWithExactFieldsAndNoShareOrPayout` | pinned (money: request shape only) |
| `/api/host-tip/prepare` | POST JSON `hostMemberId, amount, requestId` (+ `clubId`, `note`) | `K60HostTipContractTests.testPrepareIsPostJSONWithHostAmountRequestIDClubNoteAndIsNeverAPayment`, `testPrepareWithoutClubOrNoteSendsOnlyHostAmountRequestIDAndChannelOffIsUnavailable` | pinned (money: request shape only; never a payment success) |
| `/api/host-tip/intent/mine` | GET, no body | `K60HostTipContractTests.testIntentMineIsGetWithoutBodyAndDecodesStatusAmountAndCancelFlag` | pinned |
| `/api/host-tip/intent/` | prefix of the cancel route | `K60HostTipContractTests.testCancelIsBodilessPostToIntentAndABadIDIsNotSent` | pinned (prefix) |
| `/api/host-tip/intent/{}/cancel` | POST, no body | same test | pinned |

Slice notes:
- MP fields checked: `pages/activity/list` (`id`, `title`, `subtitle`, `city`, cover, status, time), `official-inbox` (`partyId`, `status`, role, window, capacity, paused, `responsibilitySummary`), `official-mine` (`_st`, `_city`, `_mode` = `copyMode`, `_aud` = `audience`, `_canRecover` = stats `canRecoverInapp`), `official-detail` (safety notice, participation state, leaderboard). Every field these pages show is decoded, so no Core model change in this slice.
- Location share and host tip have no `docs/mp-pages/` or `docs/port/` spec (native-only); fields come from the Core wire v1 models and `HostTipSource`.
- Writes: `OfficialActionService` and `OfficialInviteTrackingService` are dormant by default; the tests open `enabled: true` explicitly, and one test checks nothing is sent while it is off. The location-share create is refused without its write approval (tested). Host tip: request shape only; no switch touched, and the tests check that none of `hostSharePercent, payChannel, payAmount, price, payableAmount` is ever sent.
- `api/official/command` is also sent by `OfficialAttendanceService` (attendance manage); this slice pins the organizer caller only.

## Slice 6 (11-29, run 6): marketing (pass market, gifts, group checkout, promotions, revenue, affiliate, referral): 21 paths

| path | method | test | status |
|---|---|---|---|
| `/api/marketing/product/list` | GET `limit=20` (no `Authorization` for a guest) | `K60MarketingContractTests.testProductListIsGetWithLimitAndDecodesCardFields`, `testProductListForAGuestSendsNoAuthorization` | pinned |
| `/api/marketing/product/orders` | GET `limit=20` | `K60MarketingContractTests.testOrdersIsGetWithLimitAndDecodesStateAmountAndDay` | pinned |
| `/api/marketing/product/gifts/bought` | GET `limit=20` | `K60MarketingContractTests.testGiftsReadBoughtThenReceivedWithLimitAndDecodeStatesAndDeadline` | pinned |
| `/api/marketing/product/gifts/received` | GET `limit=20` | same test | pinned |
| `/api/marketing/product/{}` | GET (no query) | `K60MarketingContractTests.testProductDetailIsGetByIDAndRefusesActionSegments`, `testMarketingProductIsGetByIDAndDecodesTheListCard` | pinned (PlatformPass and G6 callers) |
| `/api/marketing/product/` | prefix of the detail route (`PlatformPass.productDetailPrefix`) | `K60MarketingContractTests.testProductDetailIsGetByIDAndRefusesActionSegments` | pinned (prefix; `quote`/`order`/`list` ids refused, not sent) |
| `/api/marketing/product` | prefix (`PWaveReader.product`) | covered by the detail rows above | pinned (prefix) |
| `/api/marketing/product/quote` | POST JSON `productId, quantity, fulfillmentKind` | `K60MarketingContractTests.testQuoteIsPostJSONWithProductQuantityFulfillmentAndDecodesCheckoutRows`, `testQuoteWithoutTotalsKeepsThemUnknown` | pinned (money: request shape only) |
| `/api/marketing/product/order` | POST JSON `productId, payMode, quantity, fulfillmentKind, quoteSign, quoteExpiresAt, requestId` | `K60MarketingContractTests.testOrderIsPostJSONEchoingTheQuoteAndDecodesOrder` | pinned (money: request shape only) |
| `/api/marketing/product/orders/{}/pay` | POST JSON `{}` (no provider field) | `K60MarketingContractTests.testProductOrderPayIsPostWithEmptyJSONAndNoProviderField` | pinned (money: request shape only) |
| `/api/marketing/product/gifts/claim` | POST JSON `token, requestId` | `K60MarketingContractTests.testClaimIsPostJSONWithTokenAndRequestIDAndDecodesRegistration`, `testGiftClaimSourceIsPostJSONWithTokenAndRequestIDAndDecodesOutcomes`, `testMoneyWritesSendNothingWhileThePaymentSwitchIsClosed` | pinned (PlatformPass + gift landing source) |
| `/api/marketing/product/orders/{}` | GET: constant `PlatformPass.productOrderDetailPath` only | none: no Core method sends it | gap → member lane (MP `market/pass` `_verify` reads it) |
| `/api/marketing/group-checkout/quote` | POST JSON `productId, quantity` | `K60MarketingContractTests.testGroupCheckoutQuoteIsPostJSONWithProductAndQuantityAndDecodesServerTotal` | pinned |
| `/api/marketing/group-checkout/create` | never sent (`WP07CommerceClient.create` throws `.closed`) | `K60MarketingContractTests.testGroupCheckoutCreateAndActivateStayClosedAndSendNothing` | pinned (closed; money kind `.payment`) |
| `/api/marketing/group-checkout/` | prefix (offline idempotent queue) | same test | pinned (prefix) |
| `/api/marketing/product/activate` | never sent (`WP07CommerceClient.activate` throws `.closed`) | same test | pinned (closed; money kind `.payment`) |
| `/api/marketing/promotions/catalog` | GET `ownerType=2, ownerId` | `K60MarketingContractTests.testPromotionCatalogIsGetWithOwnerTypeAndOwnerIDAndDecodesOffersPromotionsTiers` | pinned |
| `/api/marketing/revenue/author/mine` | GET (no query, no body) | `K60MarketingContractTests.testAuthorRevenueIsGetWithoutQueryAndDecodesAllocationLines` | pinned |
| `/api/marketing/attribution/claim` | not built (G6 `hiddenPaths`) | `K60MarketingContractTests.testAttributionClaimIsListedHiddenAndNoG6MethodBuildsIt` | pinned (hidden) |
| `/api/marketing/affiliate/summary` | GET `limit=20` | `K60MarketingContractTests.testAffiliateSummaryIsGetWithLimitAndDecodesCountsAndHeldAmount`, `testJourneyAffiliateIsGetWithLimit` | pinned (PWave + journey callers) |
| `/api/marketing/referral/token` | POST JSON `targetType, targetId` | `K60MarketingContractTests.testReferralTokenIsPostJSONWithTargetTypeAndTargetIDOnlyWhileThePayoutSwitchIsOpen` | pinned (payout switch; nothing sent while closed) |

Slice notes:
- **Core model fix (additive):** `PlatformPassQuote` dropped the fields the MP `market/pass` 结算 rows show (`market-view.js` `checkoutRows` / `purchaseView`: 现金 `¥totalCashAmount` with the `cashUnavailableReason` note, 积分兑换 `totalPointsAmount 积分`, and `purchaseRoute`). They are now optional `totalCashAmount`, `totalPointsAmount`, `cashUnavailableReason`, `purchaseRoute` (`Core/PlatformPass.swift`), filled by `PlatformPassQuote.decode`; the init takes them as defaulted trailing parameters, so existing callers are unchanged. No screen was touched; the member lane can draw the rows.
- Money writes (quote, order, product pay, gift claim, referral token): request shape only. The tests open `ReleaseMoneyWriteSwitch.testDerivation` for `.payment` (or `.payout` for the referral token) inside the test and reset it in `tearDown`; no switch code changed. One test checks that quote, order, claim and pay send nothing while the switch is closed. Group create and activate stay `throws -> Never` and send nothing.
- `api/marketing/product/orders/{}` (MP `market/pass` `_verify`) has only a path constant; no Core method reads it. Left as a gap for the member lane, not added here (it is a new read, not a decoder fix).
- MP specs used: `docs/mp-pages/subpackageMember/market/{pass,passes,gift}/index.md`, `pages/activity/baoming/baoming.md` (promotions catalog) and `origin/mp-source:subpackageMember/utils/market-view.js`.
- `api/onboarding/get|submit` moved to the next slice: the flow is `@MainActor @Observable` with storage + lease state, so it needs its own harness.

## Slice 7 (11-29): group poll, own-media preview/retry, MOD creator settlement, MOD upgrade versions: 15 paths

| path | method | test | status |
|---|---|---|---|
| `/api/im/poll/create-receipt` | GET `conversation_id, client_poll_key` | `K60GroupPollContractTests.testCreationReceiptIsGetWithConversationAndPollKeyAndDecodesAppliedPoll` | pinned |
| `/api/im/poll/result` | POST multipart `poll_id` | `K60GroupPollContractTests.testResultIsPostFormWithPollIDAndDecodesTalliesAndMyChoice` | pinned |
| `/api/im/poll/create` | POST JSON `conversationId, clientPollKey, question, options, deadlineAt` | `K60GroupPollContractTests.testCreateIsPostJSONWithDraftKeysAndDecodesTheNewCard` | pinned |
| `/api/im/poll/vote` | POST JSON `pollId, optionId` | `K60GroupPollContractTests.testVoteIsPostJSONWithPollAndOptionAndDecodesMyOption` | pinned |
| `/api/im/poll/close` | POST JSON `pollId, expectedVersion` | `K60GroupPollContractTests.testCloseIsPostJSONWithPollAndExpectedVersionAndDecodesClosedNextVersion`, `testRoutesOutsideTheEnabledGrantSendNothing` | pinned (nothing sent outside `enabledPaths`) |
| `/api/media/asset/{}/retry` | POST, no body, no query | `K60MediaAssetContractTests.testRetryIsPostWithoutBodyOrQueryAndAcceptsTheOkEnvelope`, `testRetryRejectionCodeSurfacesAsRejected` | pinned (MP `pages/privacy` 重新提审) |
| `/api/media/asset/{}/preview` | GET, no body, no query; decodes `authorPreviewUrl` | `K60MediaAssetContractTests.testAudioPreviewIsGetWithoutBodyAndDecodesAuthorPreviewURL`, `testModelPreviewIsTheSameGetAndRefusesAnUnapprovedOrigin` | pinned (audio + 3D model routes) |
| `/api/mod-settlement/mine` | GET `limit=100` (+ `before` on the next page) | `K60ModContractTests.testOverviewReadsTheLedgerWithLimitThenQualificationAndDecodesRows`, `testNextPageIsGetWithLimitAndBeforeAndDecodesOlderDraftRow` | pinned (read only; no write route in Core) |
| `/api/mod-settlement/mine/qualification` | GET (no query) | `K60ModContractTests.testOverviewReadsTheLedgerWithLimitThenQualificationAndDecodesRows` | pinned |
| `/api/mod-settlement/mine/{id}` | GET (no query) | `K60ModContractTests.testDetailIsGetByIDWithoutQueryAndDecodesTheRecord` | pinned |
| `/api/mod-settlement/mine/income` | GET (no query; `before` with a cursor) | `K60ModContractTests.testIncomePageIsGetWithoutQueryAndDecodesCreatorAllocationFacts`, `testIncomePageWithCursorSendsOnlyBefore`, `testIncomeEnvelopeWithAnUnknownFieldIsRefused` | pinned |
| `/api/mod-settlement/mine/income/{orderKey}` | GET (no query) | `K60ModContractTests.testIncomeDetailThenRevisionsAreGetWithOrderKeyAndAsOf` | pinned |
| `/api/mod-settlement/mine/income/{orderKey}/revisions` | GET `asOf` (+ `before`) | same test | pinned |
| `/api/mod-upgrade/` | prefix of the upgrade routes | `K60ModContractTests.testUpgradeVersionsIsGetUnderTheLicenseWithBeforeAndDecodesThePage` | pinned (prefix) |
| `/api/mod-upgrade/licenses/{}/versions` | GET `before` | same test | pinned (read; `stage` stays behind `stageApprovalReference`, `canStage` false) |

Slice notes:
- No Core model change: the poll, media and settlement decoders already keep every field the native screens show. The MP has no poll or MOD settlement page (both are native-only W18 surfaces); `pages/privacy` only reads `reviewState`/`reviewReason` and the preview URL, which are decoded.
- The settlement income envelope is strict (unknown fields are refused); one test pins that.
- Money: none in this slice. The settlement reader has GET routes only. The upgrade fixture uses the `merchant` role, as the workshop upgrade flow does.
- Not compiled here (no Swift compiler in the cloud). The 03:10 traps were followed, and locals no longer shadow helper methods (`makeReader`, `makeContext`).

## Slice 8 (11-29): IM file / voice / video message media, unread total: 26 paths

| path | method | test | status |
|---|---|---|---|
| `/api/im/file/upload` | POST multipart `conversation_id, upload_request_id, source_sha256` + `file` part | `K60IMMediaContractTests.testFileUploadIsPostMultipartWithConversationRequestHashAndFileAndDecodesPendingScan, testFileUploadAndScanSendNothingWhileTheirSwitchesAreClosed` | pinned (`uploadEnabled` switch) |
| `/api/im/file/scan` | POST multipart `conversation_id, upload_request_id, source_sha256` (no file part) | `K60IMMediaContractTests.testFileScanIsPostFormWithoutFilePartAndDecodesCleanApproved` | pinned (`scanEnabled` switch) |
| `/api/im/file/message` | prefix of the file message routes (owner grant) | `K60IMMediaContractTests.testMessageMediaTemplatesAreGetWithOneNumericIDSegment` | pinned (grant prefix) |
| `/api/im/file/message/` | prefix of the `{id}` templates (route mark) | `K60IMMediaContractTests.testFilePreviewIsAuthorizationThenPreviewGetsByMessageIDThenOneUnauthenticatedMediaRead` | pinned (prefix) |
| `/api/im/file/message/{}/authorization` | GET, no query, no body; decodes `source, message` | `K60IMMediaContractTests.testFilePreviewIsAuthorizationThenPreviewGetsByMessageIDThenOneUnauthenticatedMediaRead` | pinned (read before and after the media read) |
| `/api/im/file/message/{id}/authorization` | template `.imFilePreviewStatus`, GET, one positive numeric id | `K60IMMediaContractTests.testMessageMediaTemplatesAreGetWithOneNumericIDSegment` | pinned |
| `/api/im/file/message/{}/preview` | GET, no query; decodes `source, message_id, conversation_id, reference, state, url, expires_in_seconds` | `K60IMMediaContractTests.testFilePreviewIsAuthorizationThenPreviewGetsByMessageIDThenOneUnauthenticatedMediaRead, testFilePreviewFromAnUnapprovedOriginNeverReadsMedia` | pinned (media read has no `Authorization`; unapproved origin is never fetched) |
| `/api/im/file/message/{id}/preview` | template `.imFilePreview` | `K60IMMediaContractTests.testMessageMediaTemplatesAreGetWithOneNumericIDSegment` | pinned |
| `/api/im/file/delete` | catalogue only (`channelsSocialOwnerGrant`) | `K60IMMediaContractTests.testMediaDeleteRoutesAreCataloguedOnly` | catalogued; no Core client sends it |
| `/api/im/voice/upload` | POST multipart `conversation_id, upload_request_id, source_sha256` + `file` (`voice.m4a`, `audio/mp4`) | `K60IMMediaContractTests.testVoiceUploadIsPostMultipartWithM4AFilePartAndDecodesHeldAsset` | pinned (`uploadEnabled` switch) |
| `/api/im/voice/message` | prefix of the voice message routes (owner grant) | `K60IMMediaContractTests.testMessageMediaTemplatesAreGetWithOneNumericIDSegment` | pinned (grant prefix) |
| `/api/im/voice/message/` | prefix of the `{id}` templates (route mark) | `K60IMMediaContractTests.testVoicePlaybackIsGetByMessageIDWithAudioAcceptAndReturnsTheBytes` | pinned (prefix) |
| `/api/im/voice/message/{}` | GET, `Accept: audio/mp4`, no query; returns raw bytes | `K60IMMediaContractTests.testVoicePlaybackIsGetByMessageIDWithAudioAcceptAndReturnsTheBytes, testVoicePlaybackSendsNothingWhileTheSwitchIsClosed` | pinned (`playbackEnabled` switch) |
| `/api/im/voice/message/{id}` | template `.imVoicePlayback` | `K60IMMediaContractTests.testMessageMediaTemplatesAreGetWithOneNumericIDSegment` | pinned |
| `/api/im/voice/message/{}/authorization` | GET, no query; decodes `source, message` (same `IMVoiceReference`) | `K60IMMediaContractTests.testVoicePlaybackAuthorizationIsGetByMessageIDAndChecksTheSameReference` | pinned |
| `/api/im/voice/message/{id}/authorization` | template `.imVoicePlaybackStatus` | `K60IMMediaContractTests.testMessageMediaTemplatesAreGetWithOneNumericIDSegment` | pinned |
| `/api/im/voice/delete` | catalogue only | `K60IMMediaContractTests.testMediaDeleteRoutesAreCataloguedOnly` | catalogued; no Core client sends it |
| `/api/im/video/receipt` | GET `conversation_id, upload_request_id, source_sha256`; decodes `video_review_state, cover_review_state, reference{durationMS,width,height}` | `K60IMMediaContractTests.testVideoReceiptIsGetWithConversationRequestHashAndDecodesCoverlessReference` | pinned |
| `/api/im/video/message` | prefix of the video message routes (owner grant) | `K60IMMediaContractTests.testMessageMediaTemplatesAreGetWithOneNumericIDSegment` | pinned (grant prefix) |
| `/api/im/video/message/` | prefix of the `{id}` templates (route mark) | `K60IMMediaContractTests.testVideoPreviewIsAuthorizationThenPreviewGetsAndSkipsTheCoverWhenNull` | pinned (prefix) |
| `/api/im/video/message/{}/authorization` | GET, no query; decodes `source, message` | `K60IMMediaContractTests.testVideoPreviewIsAuthorizationThenPreviewGetsAndSkipsTheCoverWhenNull` | pinned |
| `/api/im/video/message/{id}/authorization` | template `.imVideoPreviewStatus` | `K60IMMediaContractTests.testMessageMediaTemplatesAreGetWithOneNumericIDSegment` | pinned |
| `/api/im/video/message/{}/preview` | GET, no query; decodes `videoURL, coverURL (null), reference, expires_in_seconds` | `K60IMMediaContractTests.testVideoPreviewIsAuthorizationThenPreviewGetsAndSkipsTheCoverWhenNull` | pinned (null cover is not fetched) |
| `/api/im/video/message/{id}/preview` | template `.imVideoPreview` | `K60IMMediaContractTests.testMessageMediaTemplatesAreGetWithOneNumericIDSegment` | pinned |
| `/api/im/video/delete` | catalogue only | `K60IMMediaContractTests.testMediaDeleteRoutesAreCataloguedOnly` | catalogued; no Core client sends it |
| `/api/im/unread-total` | POST, empty form; decodes `data` total (null → 0, negative refused) | `K60IMMediaContractTests.testUnreadTotalIsPostWithEmptyFormAndDecodesTheServerTotal, testUnreadTotalNullDataIsZeroAndNegativeIsRefused` | pinned (MP `pages/talent/list` loadImUnread) |

Slice notes:
- No Core model change: `IMFileReference`, `IMVoiceUploadReceipt`, `IMVideoReference` and the preview envelopes already keep every field the native chat bubbles show. These are native-only chat surfaces (the MP has no file/voice/video message page); the unread total is MP `pages/talent/list`.
- The three `*/delete` routes are only in `channelsSocialOwnerGrant`; no Core client sends them, so they are pinned as catalogued, not as requests.
- Money: none. Uploads and playback stay behind their switches; one test per service checks nothing is sent while closed.
- Not compiled here (no Swift compiler in the cloud). The 03:10 traps were followed: no `await` inside `XCTAssert*`, no `hash`/`description`/`name` properties, no `[Any]` equality.

## Slice 9 (11-29): IM channel chain read/recovery, in-game channel, channel message edit/unpin/sort/revisions, notification preferences and receipts, IM safety writes: 17 paths

| path | method | test | status |
|---|---|---|---|
| `/api/im/chain/info` | GET `conversation_id, chain_id, cursor, limit` (cursor `0`, limit `50`); decodes chain `title, status, maxSlots, activeCount, deadlineAt, accepting, canParticipate, canClose`, rows `memberId, position, status, content` (withdrawn → nil), `mine, hasMore, nextCursor` | `K60IMChannelContractTests.testChainInfoIsGetWithConversationChainCursorLimitAndDecodesCardRowsAndCursor` | pinned (driven through `NativeChannelChainFlow.activate`) |
| `/api/im/interaction/request` | GET `conversation_id, request_id`, no body; decodes APPLIED JOIN receipt `requestHash, result.chainVersion, activeCount, entry` | `K60IMChannelContractTests.testInteractionRequestIsGetWithConversationAndRequestIDAndRecoversAppliedJoin` | pinned (timed-out POST → `recover()` reads the same request id, journal cleared) |
| `/api/im/ingame/resolve` | POST multipart `scope, activity_id` (scope fields per target); decodes `conversationId, type, scope, bizKey, title, unread, muted, memberCount, lastMsgText, teamId, cityTeamId` | `K60IMChannelContractTests.testInGameResolveIsPostFormWithScopeAndActivityIDAndDecodesChannel` | pinned |
| `/api/im/ingame/summary` | GET `scope, city_team_id, board_id`; decodes `exists, conversationId, scope, bizKey, title, unread, muted, lastMsgText` | `K60IMChannelContractTests.testInGameSummaryIsGetWithScopeCityTeamAndBoardAndDecodesBadge, testInGameSendsNothingWhileItsPathsAreNotEnabled` | pinned (nothing sent while path not enabled) |
| `/api/im/message/edit` | POST JSON `conversation_id, request_id, message_id, expected_version, content, mention_member_ids, mention_role_ids, mention_everyone`; decodes `message_id, version, revision, changed` | `K60IMChannelContractTests.testMessageEditIsPostWithExactBodyAndDecodesNextVersion` | pinned |
| `/api/im/unpin` | POST JSON `conversation_id, request_id, message_id`; decodes `pinned=false, unpinned=true` | `K60IMChannelContractTests.testUnpinIsPostWithConversationRequestMessageAndDecodesUnpinned` | pinned |
| `/api/im/pins/sort` | POST JSON `conversation_id, request_id, ordered_pin_ids`; decodes `updated, sort_nos` | `K60IMChannelContractTests.testPinSortIsPostWithOrderedPinIDsAndDecodesSortNumbers` | pinned |
| `/api/im/message/{}/revisions` | GET `limit` (+ `cursor` on later pages); decodes `revision_no, check_status, content` (unapproved → nil), `has_more, next_cursor` | `K60IMChannelContractTests.testRevisionsIsGetByMessageIDWithLimitAndHidesUnapprovedContent, testRevisionsNextPageSendsCursor` | pinned |
| `/api/im/message/\(messageID.rawValue)/revisions` | same route as above (service interpolation) | `K60IMChannelContractTests.testRevisionsIsGetByMessageIDWithLimitAndHidesUnapprovedContent` | pinned (path `/api/im/message/8/revisions`) |
| `/api/im/notify-pref` | GET, no query (directory) or `scope_type, scope_id`; POST JSON `request_id, scope_type, scope_id, level, version, muted_until, quiet_start, quiet_end, quiet_tz, suppress_broadcast, suppress_team_status, show_preview`; decodes rows `level, effective, permanent_muted, muted_until, quiet_*, suppress_*, show_preview (nil = inherit), version`, defaults, `server_time`, APPLIED receipt | `K60IMChannelContractTests.testNotifyPrefDirectoryIsGetWithoutQueryAndDecodesRowsAndDefaults, testNotifyPrefScopedReadIsGetWithScopeTypeAndScopeID, testNotifyPrefSaveIsPostWithExactBodyAndDecodesAppliedReceipt` | pinned |
| `/api/im/notification-requests/{}` | GET, no query, no body; decodes `status, operation, scope_*, result.muted_until/permanent_muted`; NOT_FOUND → `outcome UNKNOWN`, no result | `K60IMChannelContractTests.testNotificationRequestReceiptIsGetByRequestIDWithoutQueryAndDecodesAppliedMute, testNotificationRequestNotFoundIsUnknownWithoutResult` | pinned |
| `/api/im/notification-requests/` | prefix of the receipt route (`lookupPath`) | `K60IMChannelContractTests.testNotificationRequestReceiptIsGetByRequestIDWithoutQueryAndDecodesAppliedMute` | pinned (prefix) |
| `/api/im/notification-requests` | catalogue prefix of the same route | `K60IMChannelContractTests.testNotificationRequestReceiptIsGetByRequestIDWithoutQueryAndDecodesAppliedMute` | pinned (prefix) |
| `/api/im/delete` | POST multipart `conversation_id` (MP im/list `onRowDelete`) | `K60IMChannelContractTests.testIMDeleteIsPostFormWithConversationIDOnly` | pinned |
| `/api/im/report` | POST multipart `message_id, reason` (fixed `用户举报` or the chosen reason) | `K60IMChannelContractTests.testIMReportIsPostFormWithMessageIDAndReason` | pinned (MP im/chat 举报) |
| `/api/im/block` | POST multipart `target_member_id`; server `code 403` envelope throws | `K60IMChannelContractTests.testIMBlockAndUnblockArePostFormWithTargetMemberID, testIMSafetyRefusesServerErrorAndSendsNothingWhenPathIsClosed` | pinned (MP im/chat 拉黑) |
| `/api/im/unblock` | POST multipart `target_member_id` | `K60IMChannelContractTests.testIMBlockAndUnblockArePostFormWithTargetMemberID` | pinned (MP im/chat 解除拉黑) |

Slice notes:
- No Core model change: `NativeChannelChainPage`, `InGameChannelRef`/`InGameChannelSummary`, `NativeChannelMessageResult`/`RevisionPage`, `NativeChannelNotificationPreference` and the receipts already keep every field the native channel screens show. In-game channel and IM safety follow MP `subpackageB/pages/im/list` and `im/chat`; chain, pins, revisions and notification preferences are native-only channel surfaces.
- The chain receipt decoder is `fileprivate`, so `interaction/request` is driven through `NativeChannelChainFlow`: a join POST that times out leaves the journal pending, and `recover()` reads the same request id and settles it. The POST is checked for shape only.
- Money: none. Writes stay behind their route grants (`enabledPaths`, notification authority, message authority); the in-game and IM safety tests also check that nothing is sent while a path is closed.
- Not compiled here (no Swift compiler in the cloud). The 03:10 traps were followed: no `await` inside `XCTAssert*`, no `hash`/`description`/`name` properties, no `[Any]` equality (the pin-sort body is cast to `[String]`).

## Slice 10 (11-29): templated official actions, event attendance, official merchant invites, own-media list/status: 14 paths

| path | method | test | status |
|---|---|---|---|
| `/api/official/events/{}/complete` | POST, no body | `K60OfficialActionContractTests.testCompleteIsBodilessPostToEventAndIsAcknowledged` | pinned (adapter `enabled` opened in the test) |
| `/api/official/events/{}/arrivals` | POST JSON `missionCode, latitude, longitude, accuracyM, sessionId, requestId` | `K60OfficialActionContractTests.testArrivalIsPostJSONWithMissionLocationSessionRequestIDAndDecodesResult`, `testArrivalWithoutTheResultShapeIsUnknown` | pinned |
| `/api/official/v2/parties/{}/ACCEPT` | POST JSON `{}` | `K60OfficialActionContractTests.testPartyAcceptIsPostToUppercaseActionWithEmptyJSONBody` | pinned |
| `/api/official/v2/parties/{}/DECLINE` | POST JSON `reason` | `K60OfficialActionContractTests.testPartyDeclineIsPostWithReasonOnly` | pinned |
| `/api/official/v2/parties/{}/WITHDRAW` | POST JSON `reason` | `K60OfficialActionContractTests.testPartyWithdrawIsPostWithReasonAndARejectionKeepsServerSentence` | pinned |
| `/api/official/v2/organizer-invites/{}/accept` | POST, no body when there is no reason | `K60OfficialActionContractTests.testOrganizerInviteAcceptIsBodilessPostToLowercaseAction` | pinned |
| `/api/official/v2/organizer-invites/{}/decline` | POST JSON `reason` | `K60OfficialActionContractTests.testOrganizerInviteDeclineIsPostWithReasonBody`, `testOrganizerWithdrawAndClosedAdapterSendNothing` | pinned |
| `/api/official/events/{}/attendance` | GET (no query) | `K60OfficialActionContractTests.testAttendanceIsGetWithoutQueryAndDecodesMeetingContactDutyAndMine`, `testAttendanceForbiddenIsUnauthorizedAndNoTokenSendsNothing` | pinned (model fix, below) |
| `/api/official/events/{}/attendance/manage` | GET (no query) | `K60OfficialActionContractTests.testAttendanceManageIsGetForOrganizerAndOlderServerLeavesNewFieldsEmpty` | pinned |
| `/api/official/events/{}/share-code` | POST, no data (path builder only) | `K60OfficialActionContractTests.testShareCodePathIsTheEventShareCodeRoute` | pinned (path; Core has no sender) |
| `/api/official/broadcast/{}/recover` | POST, no body, no query (request builder) | `K60OfficialActionContractTests.testBroadcastRecoverIsBodilessPostToBroadcastID` | pinned (builder; Core does not send it) |
| `/api/official/merchant-invites` | GET, no body | `K60OfficialActionContractTests.testMerchantInvitesIsGetWithoutBodyAndDecodesRewardStageDeadline` | pinned (merchant-facing list on `pages/coop/list`, read only) |
| `/api/media/asset/list` | GET (no query; `beforeId` for older pages) | `K60MediaAssetContractTests.testListIsGetWithoutQueryAndDecodesStateReasonTypeAndUploadDate`, `testListOlderPageSendsOnlyBeforeIDAndRefusesRowsNotOlderThanTheCursor` | pinned (model fix, below) |
| `/api/media/asset/{}` | GET (no query) | `K60MediaAssetContractTests.testStatusIsGetByAssetIDAndDecodesTheSameRow`, `testStatusForAnotherAssetIsMalformed` | pinned |
| `/api/mod-commerce/*` (offers, orders, licenses, native-transactions/restore) | — | — | not pinnable as-is: `WorkshopCommerceService` builds its own `URLSession` and takes no `HTTPTransport`, so no recording transport can be injected. Making it injectable is a Core API change, not an additive decoder fix; left for the workshop owner. |

Slice notes:
- **Core model fix (additive):** `OfficialAttendanceSnapshot` dropped fields the MP `components/event-attendance` card shows: `config.role` / `config.backupRole` (值班岗位 / 备用岗位 next to the phone numbers), `config.dutyStart` / `dutyEnd` (the `dutyWindow` line, 北京时间) and the top-level `receiving` / `receivingReason` (the not-receiving sentence). They are now optional `role`, `backupRole`, `dutyStartMs`, `dutyEndMs`, `receiving`, `receivingReason` (`Core/OfficialAttendanceService.swift`), defaulted vars so existing inits are unchanged; older servers that omit them still decode.
- **Core model fix (additive):** `OwnMediaAsset` dropped `createdAt`, which MP `pages/privacy` shows as `uploadTimeText` (OR-042). It is now `uploadDate` (`yyyy-MM-dd`, empty when unreadable), filled by both the list and the status decoders with the MP rules: a `yyyy-MM-dd…` string keeps its date part, epoch ms or ISO 8601 become a Beijing date (`Core/OwnMediaReview.swift`, `Core/OwnMediaStatus.swift`). No screen was touched; the privacy lane can show it.
- Money: none in this slice. The official actions are free signup / attendance / party responses; `OfficialActionService` stays dormant by default and the tests open `enabled: true` explicitly, with one test checking nothing is sent while it is closed.
- Not compiled here (no Swift compiler in the cloud). The 03:10 and 12:40 traps were followed: no `await` inside `XCTAssert*`, no `hash`/`description`/`name` properties, no `[Any]` equality, `try` on every `APIConfiguration(...)` and throwing helper (`actions(_:)`, `configuration()`), and every Core symbol was grepped for its signature.

## Slice 11 (11-29): IM inbox and chat (conversations, messages, start, send, send-receipt, read, mute) and club channel moderation: 12 paths

| path | method | test | status |
|---|---|---|---|
| `/api/im/conversations` | POST multipart, no fields | `K60IMMessagingContractTests.testConversationsIsPostFormWithoutFieldsAndDecodesCounterpartyUnreadMutedAndChannelContext` | pinned |
| `/api/im/messages` | POST multipart `conversation_id, cursor_id, size` | `K60IMMessagingContractTests.testMessagesIsPostFormWithConversationCursorSizeAndDecodesPageAndBlockFlags`, `testMessagesOlderPageSendsTheCursorAndRefusesRowsFromAnotherConversation` | pinned |
| `/api/im/start` | POST multipart `target_member_id` | `K60IMMessagingContractTests.testStartIsPostFormWithTargetMemberIDAndDecodesConversationID`, `testWritesSendNothingWhileTheWriteSwitchIsClosed` | pinned (write switch) |
| `/api/im/send` | POST multipart `conversation_id, msg_type, content, client_message_id` (+ `extra_json` for cards) | `K60IMMessagingContractTests.testTextSendIsPostFormWithConversationTypeContentClientIDAndDecodesSentRow`, `testImageSendIsPostFormWithMsgTypeTwoAndApprovedURLAndDecodesEchoedRow`, `testLocationCardSendIsPostFormWithExtraJSONAndDecodesLocationCard` | pinned (text, image, location card) |
| `/api/im/send-receipt` | POST multipart `conversation_id, client_message_id` | `K60IMMessagingContractTests.testTextSendReceiptIsPostFormWithConversationAndClientIDAndDecodesFoundOrNil`, `testSendReceiptForAnImageIsPostFormAndAForeignClientIDIsMalformed` | pinned |
| `/api/im/read` | POST multipart `conversation_id` | `K60IMMessagingContractTests.testReadIsPostFormWithConversationIDOnly` | pinned (MP `im/list` onRowRead) |
| `/api/im/mute` | POST multipart `conversation_id, muted` (`1`/`0`) | `K60IMMessagingContractTests.testMuteIsPostFormWithConversationAndMutedFlag` | pinned (MP `im/list` onRowMute) |
| `/api/im/moderation/actions` | GET `guild_kind, guild_id, limit` (+ `cursor` for older pages) | `K60IMModerationContractTests.testActionsIsGetWithGuildKindGuildIDLimitAndDecodesRowsAndCursor` | pinned |
| `/api/im/moderation/timeout` | POST JSON `guild_kind, guild_id, target_member_id, scope_type, scope_id, duration_sec, reason_code, reason_text, request_id, delete_message_sec` | `K60IMModerationContractTests.testTimeoutIsPostJSONWithExactBodyAndDecodesAppliedAction` | pinned (channel scope) |
| `/api/im/moderation/kick` | POST JSON, same keys, `duration_sec` 0, guild scope | `K60IMModerationContractTests.testKickIsPostJSONWithGuildScopeAndZeroDuration` | pinned |
| `/api/im/moderation/ban` | POST JSON, same keys, `delete_message_sec` window | `K60IMModerationContractTests.testBanIsPostJSONWithDeleteMessageWindow` | pinned |
| `/api/im/moderation/{}/revoke` | POST JSON `request_id, version, reason` | `K60IMModerationContractTests.testRevokeIsPostJSONToTheActionWithRequestVersionReason` | pinned |

Slice notes:
- `MessagingConversation` decodes `lastMsgType` / `lastMsgText` keys but deliberately keeps them `nil`: the list row has no status provenance and can carry recalled text (comment in `Core/MessagingContracts.swift`). The MP `im/list` row shows `previewText`; the app shows `IMConversationPreviewPolicy` (default `.redactedPlaceholder`, 打开会话查看消息), not the server preview. The test pins that the preview is withheld. This is a security choice, not a dropped field, so no model change.
- Moderation writes go out only after `prepare` then `confirm`, and the flow journals the original command before sending; the tests use an in-memory store and open every permission explicitly (`TIMEOUT_MEMBER`, `KICK_MEMBER`, `BAN_MEMBER`, `VIEW_AUDIT`). The tests also check that `prepare` refuses a kick with a duration and a direct `.revoke`.
- No money route. No Core model change in this slice.
- Not compiled here (no Swift compiler in the cloud). Traps followed: no `await` inside `XCTAssert*`, no `hash`/`description`/`name` properties, no `[Any]` equality (values cast to `String` / `NSNumber`), `try` on every `APIConfiguration(...)`, and every Core symbol was grepped for its signature (`MessagingService`, `MessageActionService`, `IMExpandedService.perform/readSent`, `NativeChannelModerationFlow.prepare/prepareRevoke/confirm/loadMore`).

## Slice 12 (11-29): IM channel roles, appeals and own moderation view, audit log, check-in write/receipt, pin, attachment descriptor, webhooks: 26 paths

| path | method | test | status |
|---|---|---|---|
| `/api/im/roles` | GET `guild_kind, guild_id, include_disabled`; POST JSON `request_id, guild_kind, guild_id, name, permissions, hoist, mentionable, reason, color, display_level` | `K60IMRoleContractTests.testRolesIsGetWithGuildAndIncludeDisabledAndDecodesEveryMPField`, `testCreateIsPostJSONWithExactBodyAndSettlesTheCreatedRole` | pinned |
| `/api/im/roles/{}` | PATCH JSON `request_id, version, permissions, reason, name, position, status, color, hoist, mentionable` (EVERYONE: `request_id, version, permissions, reason`); DELETE JSON `request_id, version, reason` | `K60IMRoleContractTests.testEditIsPatchToRoleIDWithVersionAndNoDisplayLevel`, `testEveryoneEditSendsOnlyVersionPermissionsReason`, `testDeleteIsDeleteToRoleIDWithVersionReasonAndDecodesRevokedGrants` | pinned |
| `/api/im/roles/{}/members` | PUT JSON `request_id, member_ids, scope_type, scope_id, expires_at, grant_reason` | `K60IMRoleContractTests.testRoleMembersIsPutWithMemberIDsAndGuildScope` | pinned |
| `/api/im/members/{}/roles` | PUT JSON `request_id, guild_kind, guild_id, role_ids, scope_type, scope_id, expires_at, grant_reason` | `K60IMRoleContractTests.testMemberRolesIsPutWithCompleteRoleSetAndChannelScope`, `testMemberRolesRefusesSystemOrEveryoneRoleBeforeTransport` | pinned |
| `/api/im/moderation/me` | GET `guild_kind, guild_id` | `K60IMAppealContractTests.testModerationMeIsGetWithGuildKindAndGuildIDAndDecodesSanctionFacts` | pinned |
| `/api/im/appeals` | POST JSON `guild_kind, guild_id, action_id, reason_code, reason_text, submit_request_id` | `K60IMAppealContractTests.testSubmitIsPostJSONWithExactBodyThenReadsTheAppealByID` | pinned |
| `/api/im/appeals/{}` | GET (no query) | `K60IMAppealContractTests.testAppealReadDecodesReasonTimesEvidenceAndTimeline` | pinned |
| `/api/im/appeals/{}/evidence` | POST JSON `request_id, evidence_json{text}` | `K60IMAppealContractTests.testEvidenceIsPostJSONToTheAppealWithRequestIDAndEvidenceJSON` | pinned |
| `/api/im/appeals/{}/withdraw` | POST JSON `request_id, reason` | `K60IMAppealContractTests.testWithdrawIsPostJSONToTheAppealWithRequestIDAndReason` | pinned |
| `/api/im/audit-log` | GET `guild_kind, guild_id, limit, verify` (+ `before`) | `K60IMChannelToolsContractTests.testAuditLogIsGetWithGuildLimitVerifyAndBeforeCursorAndDecodesRows`, `testAuditLogRefusesRowsFromAnotherGuild` | pinned |
| `/api/im/channel/checkin` | POST JSON `requestId, channelId, checkinDate` | `K60IMChannelToolsContractTests.testCheckinIsPostJSONWithRequestChannelDateAndSettlesTheAppliedReceipt` | pinned |
| `/api/im/channel/checkin-request` | GET `channel_id, checkin_date, request_id` | `K60IMChannelToolsContractTests.testCheckinRequestIsGetWithChannelDateRequestIDAndRecoversATimedOutWrite` | pinned |
| `/api/im/pin` | POST JSON `conversation_id, request_id, message_id`; decodes `pinned, id, sort_no` | `K60IMChannelToolsContractTests.testPinIsPostWithConversationRequestMessageAndDecodesPinnedSortNumber`, `testPinWithoutSortNumberIsMalformed` | pinned |
| `/api/im/message/{}/attachment` | GET, no query, no body | `K60IMChannelToolsContractTests.testAttachmentIsBodilessGetByMessageIDAndPendingStateIsShown`, `testAttachmentReadyDescriptorFetchesOnlyTheApprovedSignedImage`, `testAttachmentFromAnotherConversationOrRejectedIsNotDisplayed` | pinned |
| `/api/im/webhook` | none (prefix only; `NativeWebhookRuntimeRoute.url` refuses the bare prefix) | `K60IMWebhookContractTests.testPlainWebhookPrefixIsOnlyARouteTemplateAndCannotBeSent` | pinned (no sender in Core) |
| `/api/im/webhook/context` | GET `owner_id, channel_id` | `K60IMWebhookContractTests.testContextIsGetWithOwnerAndChannelAndDecodesCatalogue` | pinned |
| `/api/im/webhook/endpoints` | GET `limit, [cursor], owner_type, owner_id, channel_id`; POST JSON `request_id, owner_type, owner_id, channel_id, name, avatar_url, allowed_ips, rate_limit_per_min` | `K60IMWebhookContractTests.testEndpointListIsGetWithLimitCursorAndClubScopeAndDecodesSettings`, `testEndpointCreateIsPostWithClubScopeSettingsAndReturnsOneTimeURL` | pinned |
| `/api/im/webhook/endpoints/{}` | GET; PUT (create keys + `revision`); DELETE JSON `request_id, revision` | `K60IMWebhookContractTests.testResourceDetailsAreGetWithoutQueryAndDecodeRows`, `testEndpointUpdateIsPutWithRevisionAndDecodesNextRevision`, `testEndpointDeleteIsDeleteWithRequestIDAndRevision` | pinned |
| `/api/im/webhook/endpoints/{}/logs` | GET `limit, [cursor], [result]` | `K60IMWebhookContractTests.testEndpointLogsIsGetWithLimitAndResultAndDecodesAcceptedRow` | pinned |
| `/api/im/webhook/endpoints/{}/rotate-token` | POST JSON `request_id, revision` | `K60IMWebhookContractTests.testEndpointRotateTokenIsPostAndReturnsNewOneTimeURL` | pinned |
| `/api/im/webhook/subscriptions` | GET `limit, [cursor], owner_type, owner_id, channel_id`; POST JSON `request_id, owner_type, owner_id, channel_id, name, url, events` | `K60IMWebhookContractTests.testSubscriptionListIsGetWithLimitAndClubScopeAndDecodesDeliveryHealth`, `testSubscriptionCreateIsPostWithURLAndEventsAndReturnsOneTimeSecret` | pinned |
| `/api/im/webhook/subscriptions/{}` | GET; PUT JSON `request_id, owner_type, owner_id, channel_id, name, events, revision`; DELETE JSON `request_id, revision` | `K60IMWebhookContractTests.testResourceDetailsAreGetWithoutQueryAndDecodeRows`, `testSubscriptionUpdateIsPutWithEventsAndRevision`, `testSubscriptionDeleteIsDeleteWithRequestIDAndRevision` | pinned |
| `/api/im/webhook/subscriptions/{}/deliveries` | GET `limit, [cursor], include_payload, [state]` | `K60IMWebhookContractTests.testDeliveriesIsGetWithLimitPayloadFlagAndStateAndDecodesAttempt` | pinned |
| `/api/im/webhook/subscriptions/{}/deliveries/{}/retry` | POST JSON `request_id, revision` | `K60IMWebhookContractTests.testDeliveryRetryIsPostWithRevisionAndDecodesSameDelivery` | pinned |
| `/api/im/webhook/subscriptions/{}/rotate-secret` | POST JSON `request_id, revision` | `K60IMWebhookContractTests.testSubscriptionRotateSecretIsPostAndReturnsNewSecret` | pinned |
| `/api/im/webhook/subscriptions/{}/test` | POST JSON `request_id, revision, event_type` | `K60IMWebhookContractTests.testSubscriptionTestIsPostWithEventTypeAndDecodesDelivery` | pinned |

Slice notes:
- Role, appeal, check-in and moderation writes only go out after prepare, then confirm. Each flow journals the original command first, and the tests use in-memory stores. The check-in test also pins recovery: after a timed-out write, the flow reads `checkin-request` and does not send the POST again.
- The attachment READY test fetches the signed image from the approved media origin with no `Authorization` header, then calls `clear()`. Bytes are only signature bytes (PNG magic).
- No money route. No Core model change: every field in the fixtures decodes.
- Not compiled here (no Swift compiler in the cloud). The 03:10 and 12:40 traps were followed: no `await` inside `XCTAssert*`, no `hash`/`description`/`name` properties, no `[Any]` equality, and `try` on every `APIConfiguration(...)`, `OperationEndpointApproval(...)` and throwing helper. Every Core symbol was grepped for its signature (`NativeChannelRoleFlow`, `NativeChannelAppealFlow`, `NativeChannelAuditFlow`, `NativeChannelCheckinFlow/Service`, `NativeChannelMessageService.mutate`, `NativeChannelAttachmentPreviewFlow`, `NativeWebhookHTTPService`, `NativeWebhookRuntimeScopeProvider`).

## Slice 13 (11-29): guild channels, onboarding, private home; mod-* closed out; merchant inventory: 5 pinned + 3 not pinnable + 172 deferred-merchant

| path | method | test | status |
|---|---|---|---|
| `/api/guilds/{}/{}/channels` | GET `include_hidden` (0 / 1 for own hidden), `with_unread=1` | `K60GuildChannelContractTests.testDirectoryIsGetWithHiddenAndUnreadFlagsAndDecodesGroups`, `testDirectoryIncludingHiddenSendsIncludeHiddenOne` | pinned |
| `/api/guilds/{}/{}/channels/manage` | GET (no query) | `K60GuildChannelContractTests.testManageInventoryIsGetWithoutQueryAndDecodesRecoverableRows`, `testDirectoryLeaseDoesNotOpenManagerInventory` | pinned (manager-inventory lease only) |
| `/api/onboarding/get` | POST JSON `guild_kind, guild_id` (no query) | `K60OnboardingContractTests.testGetIsPostWithGuildKindAndIDOnlyAndDecodesPrompts` | pinned |
| `/api/onboarding/submit` | POST JSON `guild_kind, guild_id, request_id, configuration_hash, answers[prompt_id, option_ids]`; settled by GET `api/channel-platform/admission/requests/{uuid}` | `K60OnboardingContractTests.testSubmitIsPostWithFrozenAnswersThenReadsReceiptByOriginalUUID`, `testReadOnlyApprovalNeverSendsSubmit` | pinned (submit grant; journaled first) |
| `/api/native/home` | GET (no query); PUT JSON `requestId, expectedVersion, label, latitude, longitude, datum`; DELETE JSON `requestId, expectedVersion` | `K60NativeHomeContractTests.testGetHasNoQueryOrBodyAndDecodesActiveSnapshot`, `testGetDecodesDeletedSnapshotWithoutPoint`, `testSaveIsPutWithExactBodyAndDecodesSavedReceipt`, `testCooldownReceiptKeepsTheVersion`, `testDeleteIsDeleteWithRequestIDAndVersionOnly`, `testDisabledServiceSendsNothing` | pinned (`enabled` switch, off by default) |
| `/api/mod-installation/*` (`licenses/{}/options-page`, `history-page`, `compatibility`; `requests`, `requests/{}` + `/install`, `/cancel`, `/preview`, `/facts`, `/venue…`, `/template-editor…`, `/qa-editor…`, `/installed-text`) | — | — | not pinnable as-is: `ModInstallationService` builds its own ephemeral `URLSession` and takes no `HTTPTransport`. Same blocker as `mod-commerce` (slice 10); making it injectable is a Core API change for the workshop owner. |
| `/api/mod-owned-report/licenses/{}/target`, `…/reports`, `…/reports/{uuid}` | — | — | not pinnable as-is: `ModOwnedReportService` also owns its `URLSession` (no transport parameter). |
| `/api/mod-upgrade` (bare prefix in the route registry) | — | — | covered by the slice 10 `/api/mod-upgrade/` + `licenses/{}/versions` rows |

Slice notes:
- The `Next slices` list below was stale: `api/official/v2/events/{}`, `organizer-invites/{}/{}`, `parties/{}/{}` and `orient/scoring/session/{}` were already pinned in earlier slices (see the official and orient rows above). With this slice every non-merchant g–o path is either pinned or marked not pinnable.
- The directory asks for `with_unread=1`, but `NativeChannelManagementChannel` has no unread field. No spec in `docs/mp-pages/` or `docs/port/` names the server field, so no decoder change was made (no invented API). → club/IM owner: confirm the unread field name before the channel list shows unread dots.
- No money route, no Core change. Not compiled here; the 03:10 / 12:40 / 15:00 traps were followed (no `await` in `XCTAssert*`, no `hash`/`description`/`name` properties on the test case, `try` on `APIConfiguration`, `OperationEndpointApproval`, `NativeChannelManagementScope`, `NativeChannelOnboardingApproval` and every throwing helper, no `[Any]` equality, heterogeneous JSON literals typed as `[String: Any]` before they are passed as `Any`). Signatures were grepped: `NativeChannelManagementHTTPService.init`, `NativeChannelManagementApproval.init`, `NativeChannelManagementDispatching`, `NativeChannelOnboardingFlow.init/activate/prepare/confirm`, `PrivateHomeService.init/load/mutate`, `PrivateHomeMutation.init`, `PrivateHomePoint.parse`.

### Merchant g–o paths (deferred-merchant)
Merchant screens are out of scope for round 3 (owner 11-28: merchant tasks are not rushed). One row per path, so the slice inventory is complete; these get contract tests when merchant work starts.

| path | method | test | status |
|---|---|---|---|
| `/api/merchant` | — | — | deferred-merchant |
| `/api/merchant/` | — | — | deferred-merchant |
| `/api/merchant/access/me` | — | — | deferred-merchant |
| `/api/merchant/aftercare/detail` | — | — | deferred-merchant |
| `/api/merchant/aftercare/list` | — | — | deferred-merchant |
| `/api/merchant/aftercare/manual-case-detail` | — | — | deferred-merchant |
| `/api/merchant/aftercare/respond` | — | — | deferred-merchant |
| `/api/merchant/authoring/draft-selection/list` | — | — | deferred-merchant |
| `/api/merchant/authoring/draft-selection/resolve` | — | — | deferred-merchant |
| `/api/merchant/authoring/drafts` | — | — | deferred-merchant |
| `/api/merchant/authoring/drafts/{}` | — | — | deferred-merchant |
| `/api/merchant/authoring/environment` | — | — | deferred-merchant |
| `/api/merchant/authoring/jobs` | — | — | deferred-merchant |
| `/api/merchant/authoring/jobs/cancel` | — | — | deferred-merchant |
| `/api/merchant/authoring/main-line` | — | — | deferred-merchant |
| `/api/merchant/authoring/player` | — | — | deferred-merchant |
| `/api/merchant/authoring/player/` | — | — | deferred-merchant |
| `/api/merchant/authoring/player/{}/game` | — | — | deferred-merchant |
| `/api/merchant/authoring/player/{}/requests/{}` | — | — | deferred-merchant |
| `/api/merchant/authoring/player/{merchantId}/game` | — | — | deferred-merchant |
| `/api/merchant/authoring/player/{merchantId}/requests/{requestId}` | — | — | deferred-merchant |
| `/api/merchant/authoring/public` | — | — | deferred-merchant |
| `/api/merchant/authoring/releases` | — | — | deferred-merchant |
| `/api/merchant/authoring/releases/{}/withdraw` | — | — | deferred-merchant |
| `/api/merchant/business-status` | — | — | deferred-merchant |
| `/api/merchant/business-status/update` | — | — | deferred-merchant |
| `/api/merchant/chapter-application/apply` | — | — | deferred-merchant |
| `/api/merchant/chapter-application/audit` | — | — | deferred-merchant |
| `/api/merchant/chapter-application/invitable` | — | — | deferred-merchant |
| `/api/merchant/chapter-application/invite` | — | — | deferred-merchant |
| `/api/merchant/chapter-application/invite/respond` | — | — | deferred-merchant |
| `/api/merchant/chapter-application/invite/revoke` | — | — | deferred-merchant |
| `/api/merchant/chapter-application/mine` | — | — | deferred-merchant |
| `/api/merchant/chapter-application/offer/remove` | — | — | deferred-merchant |
| `/api/merchant/chapter-application/owner-list` | — | — | deferred-merchant |
| `/api/merchant/chapter-application/owner-mine` | — | — | deferred-merchant |
| `/api/merchant/chapter-application/withdraw` | — | — | deferred-merchant |
| `/api/merchant/chapter-node/audit` | — | — | deferred-merchant |
| `/api/merchant/chapter-node/live-checkin-code` | — | — | deferred-merchant |
| `/api/merchant/chapter-node/mine` | — | — | deferred-merchant |
| `/api/merchant/chapter-node/npc/detail` | — | — | deferred-merchant |
| `/api/merchant/chapter-node/npc/save` | — | — | deferred-merchant |
| `/api/merchant/chapter-node/npc/voice/enroll` | — | — | deferred-merchant |
| `/api/merchant/chapter-node/npc/voice/reset` | — | — | deferred-merchant |
| `/api/merchant/chapter-node/npc/voice/status` | — | — | deferred-merchant |
| `/api/merchant/chapter-node/pending` | — | — | deferred-merchant |
| `/api/merchant/chapter-node/poster-code` | — | — | deferred-merchant |
| `/api/merchant/chapter-node/submit` | — | — | deferred-merchant |
| `/api/merchant/city-node/claim` | — | — | deferred-merchant |
| `/api/merchant/city-node/claim/cancel` | — | — | deferred-merchant |
| `/api/merchant/city-node/claimable` | — | — | deferred-merchant |
| `/api/merchant/city-node/list` | — | — | deferred-merchant |
| `/api/merchant/city-node/offline` | — | — | deferred-merchant |
| `/api/merchant/city-node/poster-code` | — | — | deferred-merchant |
| `/api/merchant/city-node/save` | — | — | deferred-merchant |
| `/api/merchant/city-node/template/submit` | — | — | deferred-merchant |
| `/api/merchant/city-value/event/{}/benefit` | — | — | deferred-merchant |
| `/api/merchant/city-value/events` | — | — | deferred-merchant |
| `/api/merchant/city-value/report` | — | — | deferred-merchant |
| `/api/merchant/city-value/result/{}` | — | — | deferred-merchant |
| `/api/merchant/claims/status` | — | — | deferred-merchant |
| `/api/merchant/claims/submit` | — | — | deferred-merchant |
| `/api/merchant/clubs` | — | — | deferred-merchant |
| `/api/merchant/commerce/` | — | — | deferred-merchant |
| `/api/merchant/commerce/capabilities` | — | — | deferred-merchant |
| `/api/merchant/commerce/order` | — | — | deferred-merchant |
| `/api/merchant/commerce/order/status` | — | — | deferred-merchant |
| `/api/merchant/coop-profile` | — | — | deferred-merchant |
| `/api/merchant/coop-profile/save` | — | — | deferred-merchant |
| `/api/merchant/coupon-summary` | — | — | deferred-merchant |
| `/api/merchant/crm/broadcast` | — | — | deferred-merchant |
| `/api/merchant/crm/broadcast/preview` | — | — | deferred-merchant |
| `/api/merchant/crm/campaigns` | — | — | deferred-merchant |
| `/api/merchant/crm/campaigns/` | — | — | deferred-merchant |
| `/api/merchant/crm/campaigns/{}` | — | — | deferred-merchant |
| `/api/merchant/crm/campaigns/{}/{}` | — | — | deferred-merchant |
| `/api/merchant/crm/campaigns/coupons` | — | — | deferred-merchant |
| `/api/merchant/crm/campaigns/preview` | — | — | deferred-merchant |
| `/api/merchant/crm/customers` | — | — | deferred-merchant |
| `/api/merchant/crm/customers/61001/contact` | — | — | deferred-merchant |
| `/api/merchant/crm/customers/61001/detail` | — | — | deferred-merchant |
| `/api/merchant/crm/customers/{}/contact` | — | — | deferred-merchant |
| `/api/merchant/crm/customers/{}/detail` | — | — | deferred-merchant |
| `/api/merchant/crm/customers/{}/notes` | — | — | deferred-merchant |
| `/api/merchant/crm/customers/{}/notes/hide` | — | — | deferred-merchant |
| `/api/merchant/crm/customers/{}/tags` | — | — | deferred-merchant |
| `/api/merchant/crm/customers/{}/tags/remove` | — | — | deferred-merchant |
| `/api/merchant/crm/customers/list` | — | — | deferred-merchant |
| `/api/merchant/crm/customers/tags/batch` | — | — | deferred-merchant |
| `/api/merchant/crm/exports` | — | — | deferred-merchant |
| `/api/merchant/crm/exports/` | — | — | deferred-merchant |
| `/api/merchant/crm/exports/74001/download` | — | — | deferred-merchant |
| `/api/merchant/crm/exports/74001/status` | — | — | deferred-merchant |
| `/api/merchant/crm/exports/{}/status` | — | — | deferred-merchant |
| `/api/merchant/crm/exports/{}/download` | — | — | deferred-merchant |
| `/api/merchant/crm/marketing-consents` | — | — | deferred-merchant |
| `/api/merchant/crm/marketing-consents/result` | — | — | deferred-merchant |
| `/api/merchant/crm/segments` | — | — | deferred-merchant |
| `/api/merchant/dashboard` | — | — | deferred-merchant |
| `/api/merchant/decor/save` | — | — | deferred-merchant |
| `/api/merchant/desk/anchor` | — | — | deferred-merchant |
| `/api/merchant/desk/anchor/save` | — | — | deferred-merchant |
| `/api/merchant/desk/arrivals/today` | — | — | deferred-merchant |
| `/api/merchant/desk/products` | — | — | deferred-merchant |
| `/api/merchant/desk/products/detail` | — | — | deferred-merchant |
| `/api/merchant/desk/products/sku/save` | — | — | deferred-merchant |
| `/api/merchant/desk/receipt` | — | — | deferred-merchant |
| `/api/merchant/desk/redeem/resolve` | — | — | deferred-merchant |
| `/api/merchant/desk/stores` | — | — | deferred-merchant |
| `/api/merchant/events` | — | — | deferred-merchant |
| `/api/merchant/finance/overview` | — | — | deferred-merchant |
| `/api/merchant/finance/public-transfer-batch-detail` | — | — | deferred-merchant |
| `/api/merchant/finance/public-transfer-batches` | — | — | deferred-merchant |
| `/api/merchant/finance/redemption-detail` | — | — | deferred-merchant |
| `/api/merchant/finance/redemptions` | — | — | deferred-merchant |
| `/api/merchant/finance/settlement-entries` | — | — | deferred-merchant |
| `/api/merchant/info` | — | — | deferred-merchant |
| `/api/merchant/insight` | — | — | deferred-merchant |
| `/api/merchant/list` | — | — | deferred-merchant |
| `/api/merchant/marketing-home` | — | — | deferred-merchant |
| `/api/merchant/merchant_registration` | — | — | deferred-merchant |
| `/api/merchant/nearby` | — | — | deferred-merchant |
| `/api/merchant/npc/avatar/generate` | — | — | deferred-merchant |
| `/api/merchant/npc/avatar/status` | — | — | deferred-merchant |
| `/api/merchant/npc/knowledge-review` | — | — | deferred-merchant |
| `/api/merchant/npc/knowledge-review/request` | — | — | deferred-merchant |
| `/api/merchant/npc/profile` | — | — | deferred-merchant |
| `/api/merchant/npc/review` | — | — | deferred-merchant |
| `/api/merchant/npc/save` | — | — | deferred-merchant |
| `/api/merchant/npc/voice/enroll` | — | — | deferred-merchant |
| `/api/merchant/npc/voice/reset` | — | — | deferred-merchant |
| `/api/merchant/npc/voice/revoke` | — | — | deferred-merchant |
| `/api/merchant/npc/voice/script` | — | — | deferred-merchant |
| `/api/merchant/npc/voice/status` | — | — | deferred-merchant |
| `/api/merchant/offer-withdrawal/request/` | — | — | deferred-merchant |
| `/api/merchant/offer-withdrawal/request/current` | — | — | deferred-merchant |
| `/api/merchant/offer-withdrawal/request/result` | — | — | deferred-merchant |
| `/api/merchant/offer-withdrawal/request/withdraw` | — | — | deferred-merchant |
| `/api/merchant/operators/invite` | — | — | deferred-merchant |
| `/api/merchant/operators/invite/accept` | — | — | deferred-merchant |
| `/api/merchant/operators/invite/preview` | — | — | deferred-merchant |
| `/api/merchant/operators/invite/revoke` | — | — | deferred-merchant |
| `/api/merchant/operators/list` | — | — | deferred-merchant |
| `/api/merchant/operators/remove` | — | — | deferred-merchant |
| `/api/merchant/operators/role` | — | — | deferred-merchant |
| `/api/merchant/operators/roles` | — | — | deferred-merchant |
| `/api/merchant/orders` | — | — | deferred-merchant |
| `/api/merchant/payout-account` | — | — | deferred-merchant |
| `/api/merchant/payout-account/` | — | — | deferred-merchant |
| `/api/merchant/poi/detail` | — | — | deferred-merchant |
| `/api/merchant/predict/inbox` | — | — | deferred-merchant |
| `/api/merchant/predict/settle` | — | — | deferred-merchant |
| `/api/merchant/public-detail` | — | — | deferred-merchant |
| `/api/merchant/public-home` | — | — | deferred-merchant |
| `/api/merchant/recruit-routes` | — | — | deferred-merchant |
| `/api/merchant/relation-home` | — | — | deferred-merchant |
| `/api/merchant/reviews/{}` | — | — | deferred-merchant |
| `/api/merchant/reviews/create` | — | — | deferred-merchant |
| `/api/merchant/reviews/manage` | — | — | deferred-merchant |
| `/api/merchant/reviews/public` | — | — | deferred-merchant |
| `/api/merchant/reviews/reply` | — | — | deferred-merchant |
| `/api/merchant/reviews/reply/delete` | — | — | deferred-merchant |
| `/api/merchant/reviews/reply/receipt` | — | — | deferred-merchant |
| `/api/merchant/reviews/reply/update` | — | — | deferred-merchant |
| `/api/merchant/reviews/report` | — | — | deferred-merchant |
| `/api/merchant/share-code` | — | — | deferred-merchant |
| `/api/merchant/shop/apply` | — | — | deferred-merchant |
| `/api/merchant/subscription` | — | — | deferred-merchant |
| `/api/merchant/todo-summary` | — | — | deferred-merchant |
| `/api/merchant/upcoming-runs` | — | — | deferred-merchant |
| `/api/merchant/update` | — | — | deferred-merchant |
| `/api/merchant/verification-records` | — | — | deferred-merchant |

## Next slices

Non-merchant g–o: none left (slice 13). Open only if the owner wants them: an injectable transport for `ModInstallationService`, `ModOwnedReportService` and `WorkshopCommerceService`, then pin those routes. Merchant rows above when merchant work starts.

## Re-scan 11-29 (after merging `ui/combined-r7` @ `346d9d83c`)

Every g–o `/api/` literal in `Core/` was compared again with the tests and receipts: 475 literals, and no new non-merchant path is unpinned. The 24 leftover scan hits are prefix or interpolation fragments (`api/im/\(path)`, `official/v2/{events,parties,organizer-invites}/\(id)/…`, `orient/scoring/session/{}`) that already have concrete rows above, plus the `mod-commerce`, `mod-installation` and `mod-owned-report` routes, which stay not pinnable because they have no injectable transport. No test file was added this run. Gates: scaffold ok, a11y 0 new, contract ratchet new 0, design consistency PASS.

## Re-scan 11-29 (after merging `ui/combined-r7` @ `b3f7e9148`)

Same comparison again (1190 g–o literal hits in `Core/`, counted per file, with interpolations normalised to `{}`). No new non-merchant path is unpinned. What is left: the prefixes `/api/im/{}`, `/api/im/channel`, `/api/im/message`, `/api/official/v2/{events,parties,organizer-invites}/{}…`, whose concrete routes already have rows, and the `mod-commerce`, `mod-installation` and `mod-owned-report` routes, which still can't be pinned because they have no injectable transport. No test file was added this run. Gates: scaffold ok, a11y 0 new, contract ratchet new 0, design consistency PASS.

## Re-scan 11-29 (after merging `ui/combined-r7` @ `0d9b46e99`)

Same comparison (475 distinct g–o literals in `Core/`, interpolations normalised to `{}`). No new non-merchant path is unpinned; the 14 leftovers are the same prefixes (`/api/im/{appeals,channel,message,webhook}/`, `/api/im/chain`, `/api/im/moderation`, `/api/official/v2/{events,parties,organizer-invites}/{}…`) whose concrete routes already have rows, and the `mod-commerce`, `mod-installation`, `mod-owned-report` routes, still not pinnable without an injectable transport. No test file was added this run. Gates: a11y 0 new, contract ratchet new 0, design consistency PASS.

## Re-scan 11-29 (after merging `ui/combined-r7` @ `acc8cbab0`)

Same comparison (475 distinct g–o literals in `Core/`, interpolations normalised to `{}`, merchant included). No new path is unpinned or missing from this receipt. The 3 leftovers are the prefix fragments `/api/official/v2/{parties,organizer-invites}/{}/{}`, whose concrete routes already have rows, and `/api/mod-commerce/native-transactions/restore`, which still can't be pinned without an injectable transport. No test file was added this run.

## Re-scan 11-29 (after fast-forwarding to `ui/combined-r7` @ `15b76d486`)

Same comparison (456 distinct g–o literals in `Core/`, interpolations normalised to `{}`, merchant included). No new path is unpinned or missing from the receipts. Leftovers are the prefix fragments `/api/im/appeals/{}`, `/api/official/v2/{parties,organizer-invites}/{}/{}` (concrete routes already have rows) and `/api/mod-commerce/orders`, covered by the `mod-commerce/*` not-pinnable row (no injectable transport). No test file was added this run.

## Re-scan 11-29 (after merging `ui/combined-r7` @ `a0ed12c5c`)

Same comparison (455 distinct g–o literals in `Core/`, interpolations normalised to `{}`, merchant included). No new path is unpinned or missing from the receipts. Leftovers are the prefix fragments `/api/official/v2/events/{}`, `/api/official/v2/{parties,organizer-invites}/{}/{}` (concrete routes already have rows) and the bare `/api/mod-commerce`, `/api/mod-installation`, `/api/mod-owned-report/licenses` prefixes, covered by the not-pinnable `mod-*` rows (no injectable transport). No test file was added this run.

## Re-scan 11-29 (after fast-forwarding to `ui/combined-r7` @ `92a6b3daf`)

Same comparison (455 distinct g–o literals in `Core/`, interpolations normalised to `{}`, merchant included). No new path is unpinned or missing from the receipts. Leftovers are the prefix fragments `/api/official/v2/{parties,organizer-invites}/{}/{}` (concrete routes already have rows) and `/api/merchant/offer-withdrawal/request` (the trailing-slash base, already a deferred-merchant row). No test file was added this run.

## Re-scan 11-29 (after fast-forwarding to `ui/combined-r7` @ `f8864fbf2`)

Same comparison (456 distinct g–o literals in `Core/`, interpolations normalised to `{}`, merchant included). No new path is unpinned or missing from the receipts. Leftovers are the prefix fragments `/api/im/appeals/{}` and `/api/official/v2/{parties,organizer-invites}/{}/{}`; their concrete routes already have rows. No test file was added this run.

## Re-scan 11-30 (after fast-forwarding to `ui/combined-r7` @ `c1a3890ab`)

Same comparison (455 distinct g–o literals in `Core/`, interpolations normalised to `{}`, merchant included). No new path is unpinned or missing from the receipts. Leftovers are the prefix fragments `/api/official/v2/{parties,organizer-invites}/{}/{}`; their concrete routes already have rows. No test file was added this run.

## Re-scan 11-30 (after fast-forwarding to `ui/combined-r7` @ `a55a84742`)

Same comparison (455 distinct g–o literals in `Core/`, interpolations normalised to `{}`, merchant included). No new path is unpinned or missing from the receipts. Leftovers are the prefix fragments `/api/official/v2/{parties,organizer-invites}/{}/{}`; their concrete routes already have rows. No test file was added this run.

## Re-scan 11-30 (after fast-forwarding to `ui/combined-r7` @ `fbdc2f827`)

Same comparison (475 distinct g–o literals in `Core/`, interpolations normalised to `{}`, merchant included, `/api/v1/` prefix stripped). No new path is unpinned or missing from the receipts. Leftovers are the prefix fragments `/api/official/v2/{parties,organizer-invites}/{}/{}`; their concrete routes already have rows. No test file was added this run.

## Re-scan 11-30 (after merging `ui/combined-r7` @ `9c68ef743`)

The merge touched only `Core/IMChatCardReport.swift`, `Core/IMExpandedContracts.swift`, `Core/MPGap/Member/MemberRound2Service.swift` and `Core/OwnerDraftBrowser.swift`, and added no `/api/` literal. Same comparison (441 distinct g–o literals in `Core/` with query strings stripped, interpolations normalised to `{}`, merchant included, `/api/v1/` prefix stripped). No new path is unpinned or missing from the receipts. Leftovers are the prefix fragments `/api/official/v2/{parties,organizer-invites}/{}/{}`; their concrete routes already have rows. No test file was added this run.

## Re-scan 11-30 (after merging `ui/combined-r7` @ `f7a25b543`)

The merge touched only `Core/OrderLifecycleTeamContext.swift` and `Core/WP09AfterSaleFacts.swift`, and added no `/api/` literal. Same comparison (475 distinct g–o literals in `Core/`, query strings stripped, interpolations normalised to `{}`, merchant included, `/api/v1/` prefix stripped). No new path is unpinned or missing from the receipts. Leftovers are the prefix fragments `/api/official/v2/{parties,organizer-invites}/{}/{}`; their concrete routes already have rows. No test file was added this run.
