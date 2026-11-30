# k60-contracts (round 3): API contract tests, Core only

Lane `k60-contracts`, branch `mp/r3-k60-contracts` (from `origin/ui/combined-r7`). It takes over Cursor wave K60-B. Only Core tests change. App screens are not touched.

**How paths are enumerated.** Every `"api/..."` and `"/api/..."` string literal in `Core/` is listed and compared with the same literals in `Tests/CoreTests/`. On `ui/combined-r7` @ the 11-29 merge there were 314 distinct Core literals with no literal in any Core test. That count includes 132 concrete non-merchant paths, plus interpolated templates (`{}`) and prefixes. A path counts as pinned when one test function names the literal path and the quoted HTTP method, pins the query or body parameter names, and decodes a fixture with the app's real model type (the same rule as `tools/check_mp_contract_coverage.py`).

**Rules kept.** Money writes stay behind their switches, and only the request shape is tested. `api/club/settlements/export` is sent only when the test opens `allowsPayout`. Fixtures contain no secrets: hosts are `friend.test` / `8120.example.test`, and tokens are dummy strings. Nothing was deployed, and `main` was not touched. `swiftc` was not run (there is no compiler in the cloud), so argument labels were checked by hand against the Core declarations.

## Slice 1 (11-29): friend domain + club gap catalog, 26 paths

| path | method | test | status |
|---|---|---|---|
| `/api/friend/relationship` | GET `peer_id` | `K60FriendContractTests.testRelationshipIsGetWithPeerIDAndDecodesConversation` | pinned |
| `/api/friend/reject` | POST `peer_id, request_id, msg, expected_version` | `K60FriendContractTests.testRejectIsPostWithExactBodyAndDecodesReceipt` | pinned |
| `/api/friend/receipt` | GET `peer_id, action, request_id` | `K60FriendContractTests.testReceiptIsGetWithPeerActionRequestIDAndDecodesReview` | pinned |
| `/api/friend/metadata` | GET `peer_id` | `K60FriendContractTests.testMetadataIsGetWithPeerIDAndDecodesRemarkGroupStarAndScope` | pinned |
| `/api/friend/group/list` | GET (no query) | `K60FriendContractTests.testGroupListIsGetWithoutQueryAndDecodesDefaultAndCounts` | pinned |
| `/api/friend/group/save` | POST `id, name, position, expected_version, request_id` | `K60FriendContractTests.testGroupSaveIsPostWithExactBodyAndDecodesGroups` | pinned |
| `/api/friend/group/delete` | POST `id, move_to_group_id, expected_version, request_id` | `K60FriendContractTests.testGroupDeleteIsPostWithMoveTargetAndDecodesGroups` | pinned |
| `/api/friend/metadata/receipt` | GET `action, target_id, request_id` | `K60FriendContractTests.testMetadataReceiptIsGetWithActionTargetRequestIDAndDecodesCurrent` | pinned |
| `/api/friend/metadata/settle` | POST (offline catalog, key `request_id`) | `K60FriendContractTests.testMetadataSettleIsCatalogedButNeverSent` | pinned (not sent: `settle` has no formal writer, throws `.notSent`) |
| `/api/friend/removal/settle` | POST (offline catalog, key `request_id`) | `K60FriendContractTests.testRemovalSettleIsCatalogedWithRequestIDKey` | pinned (catalog only; no Core sender) |
| `/api/friend/progress` | GET `peer_id, expected_friend_version` | `K60FriendContractTests.testProgressIsGetWithPeerAndFriendVersionAndDecodesMeters` | pinned |
| `/api/club/activity/cancel` | POST `activityId` | `K60ClubGapContractTests.testActivityCancelContract` | pinned |
| `/api/club/activity/join` | POST `activityId` | `K60ClubGapContractTests.testActivityJoinContract` | pinned |
| `/api/club/events` | POST `clubId` | `K60ClubGapContractTests.testEventsContract` | pinned |
| `/api/club/events/Checkin` | POST `clubId, activityId, memberId, arrived, expectedVersion, reason, requestId` | `K60ClubGapContractTests.testEventsCheckinContract` | pinned |
| `/api/club/events/save` | POST `clubId, topicId, recurrenceType, startDate, startTime, occurrenceCount, customDates, capacity, defaultLeadMemberId, waitlistEnabled, offerMinutes, requestId` | `K60ClubGapContractTests.testEventsSaveContract` | pinned |
| `/api/club/lead` | GET `activityId` | `K60ClubGapContractTests.testLeadContract` | pinned |
| `/api/club/notices` | POST `clubId` | `K60ClubGapContractTests.testNoticesContract` | pinned |
| `/api/club/notices/send` | POST `clubId, audienceType, title, content, requestId` | `K60ClubGapContractTests.testNoticesSendContract` | pinned |
| `/api/club/post` | POST `clubId, limit` | `K60ClubGapContractTests.testPostContract` | pinned |
| `/api/club/post/operation` | POST `operationKind` | `K60ClubGapContractTests.testPostOperationContract` | pinned |
| `/api/club/post/operation/comment` | POST `operationKind` | `K60ClubGapContractTests.testPostOperationCommentContract` | pinned |
| `/api/club/roles` | POST `clubId` | `K60ClubGapContractTests.testRolesContract` | pinned |
| `/api/club/workbench` | POST `clubId` | `K60ClubGapContractTests.testWorkbenchContract` | pinned |
| `/api/club/settlements/export` | POST `clubId` (payout switch) | `K60ClubGapContractTests.testSettlementsExportContractStaysBehindPayoutSwitch` | pinned (money: request shape only, withheld while the switch is off) |
| `/api/coop` | POST (empty body) | `K60ClubGapContractTests.testCoopContract` | pinned |

Slice notes:
- The friend pages have no MP counterpart in `docs/mp-pages/` (friend is native-only). Field names come from the Core models and their transport policies.
- `ClubGapClient` reads only the envelope (`code`, `msg`, `errorCode`). It decodes no `data` fields, so there is nothing a decoder could drop. If a club screen later shows a `data` field from these calls, it needs a typed model first (not a gap today).
- No Core model change in this slice.

## Slice 2 (11-29, run 2): `api/im/*` family, 24 paths

| path | method | test | status |
|---|---|---|---|
| `/api/im/read-receipt` | GET `conversation_id, read_to, request_id` | `K60IMContractTests.testReadReceiptIsGetWithConversationReadToRequestIDAndDecodesOutcome` | pinned |
| `/api/im/read-state` | GET `conversation_id` | `K60IMContractTests.testReadStateIsGetWithConversationAndDecodesCursorAndUnread` | pinned |
| `/api/im/mute-receipt` | GET `conversation_id, muted, request_id` | `K60IMContractTests.testMuteReceiptIsGetWithConversationMutedRequestIDAndDecodesOutcome` | pinned |
| `/api/im/mute-state` | GET `conversation_id` | `K60IMContractTests.testMuteStateIsGetWithConversationAndDecodesMuted` | pinned |
| `/api/im/route-share-source` | POST form `topic_id` | `K60IMContractTests.testRouteShareSourceIsPostFormWithTopicIDAndDecodesShareableName` | pinned |
| `/api/im/message/recall` | POST JSON `conversation_id, request_id, message_id, expected_version, reason` | `K60IMContractTests.testMessageRecallIsPostWithExactBodyAndDecodesResult` | pinned |
| `/api/im/message/request` | GET `request_id` | `K60IMContractTests.testMessageRequestReceiptIsGetWithRequestIDAndDecodesAppliedResult` | pinned |
| `/api/im/message/mutations` | GET `conversation_id, mutation_cursor, limit` | `K60IMContractTests.testMessageMutationsIsGetWithConversationCursorLimitAndDecodesInvalidation` | pinned |
| `/api/im/pins` | GET `conversation_id` | `K60IMContractTests.testPinsIsGetWithConversationAndDecodesSummaryAndSort` | pinned |
| `/api/im/search` | GET `keyword, author_id, conversation_id, limit` (+`from, to, cursor` when set) | `K60IMContractTests.testSearchIsGetWithKeywordAuthorConversationLimitAndDecodesPage` | pinned |
| `/api/im/message/context` | GET `conversation_id, message_id, limit` | `K60IMContractTests.testMessageContextIsGetWithConversationMessageLimitAndDecodesBothSides` | pinned |
| `/api/im/unread-summary` | GET (no query) | `K60IMContractTests.testUnreadSummaryIsGetWithoutQueryAndDecodesTabsBadgeAndChannelIndex` | pinned |
| `/api/im/notify-log` | GET `limit, event, cursor` | `K60IMContractTests.testNotifyLogIsGetWithLimitEventCursorAndDecodesApnsRow` | pinned |
| `/api/im/video/policy` | GET `conversation_id` | `K60IMContractTests.testVideoPolicyIsGetWithConversationAndDecodesLimits` | pinned |
| `/api/im/video/upload` | POST multipart `conversation_id, upload_request_id, source_sha256, file` | `K60IMContractTests.testVideoUploadIsPostMultipartAndDecodesApprovedReference` | pinned |
| `/api/im/file/receipt` | GET `conversation_id, upload_request_id, source_sha256` | `K60IMContractTests.testFileReceiptIsGetWithConversationRequestHashAndDecodesCleanReference` | pinned |
| `/api/im/voice/receipt` | GET `conversation_id, upload_request_id, source_sha256` | `K60IMContractTests.testVoiceReceiptIsGetWithConversationRequestHashAndDecodesAsset` | pinned |
| `/api/im/device/attempts` | GET `installation_id, before` | `K60IMContractTests.testDeviceAttemptsIsGetWithInstallationAndBeforeAndDecodesAttempt` | pinned |
| `/api/im/chain/create` | POST JSON `requestId, conversationId, operation, title, maxSlots` (+`deadlineAt`) | `K60IMContractTests.testChainWriteRoutesArePostWithExactJSONBodyKeys` | pinned (request shape; receipt decode is driven by `NativeChannelChainLaunchTests`) |
| `/api/im/chain/join` | POST JSON `requestId, conversationId, operation, chainId, content` | `K60IMContractTests.testChainWriteRoutesArePostWithExactJSONBodyKeys` | pinned (request shape; receipt decode in `NativeChannelChainLaunchTests`) |
| `/api/im/chain/withdraw` | POST JSON `requestId, conversationId, operation, chainId` | `K60IMContractTests.testChainWriteRoutesArePostWithExactJSONBodyKeys` | pinned (request shape; receipt decode in `NativeChannelChainLaunchTests`) |
| `/api/im/chain/close` | POST JSON `requestId, conversationId, operation, chainId` | `K60IMContractTests.testChainWriteRoutesArePostWithExactJSONBodyKeys` | pinned (request shape; receipt decode in `NativeChannelChainLaunchTests`) |
| `/api/im/channel/checkin-status` | GET `channel_id` | `K60IMContractTests.testCheckinStatusIsGetWithChannelAndDecodesFactStreakHistoryPolicy` | pinned |
| `/api/im/channel/checkin-rank` | GET `channel_id, days, limit` | `K60IMContractTests.testCheckinRankIsGetWithChannelDaysLimitAndDecodesRowsAndMe` | pinned |

Slice notes:
- All 24 paths are native-only channel/IM features. There is no MP page for them in `docs/mp-pages/` or `docs/port/`, so field names come from the Core models and their validators. Each fixture is built to pass the model's own `validate`/`verify`, so a renamed or dropped field fails the test.
- No Core model change in this slice: no decoder drops a field that a screen shows.
- `api/im/chain/*` writes are `fileprivate` behind `NativeChannelChainFlow` (journal + receipt recovery). This slice pins each literal route to its route-permission method (`POST`) and the exact JSON keys `perform` encodes. The private receipt decoder is already driven end to end by `NativeChannelChainLaunchTests`.
- Still open in `api/im/*`: `channel/checkin-request` (fileprivate receipt, flow-only), `moderation/ban|kick` (`NativeChannelModerationFlow`), and the `file|video|voice/delete` and `notification-requests` literals. Those are route-catalog strings in `ChinaReviewedRouteCapability`/`BusinessRuntimeConfiguration`, not concrete senders; next slice checks them.

## Slice 3 (11-29, run 3): lane slice a–f, club catalog leftovers, club lead, city value, club notify level — 21 paths

From this run the lane owns only paths whose first segment after `/api/` (or `/api/v1/`) starts with a–f. Lanes k60-contracts-c (g–o) and k60-contracts-d (p–z) own the rest. Slice 2 (`api/im/*`) was done before the split and stays as is.

| path | method | test | status |
|---|---|---|---|
| `/api/club-compensation/quality/evidence` | POST JSON `clubId, topicId, dimension, evidenceHash` | `K60ClubGapContractTests.testEvidenceContract` | pinned |
| `/api/club/activity/detail` | POST JSON `clubId, activityId` | `K60ClubGapContractTests.testActivityDetailContract` | pinned |
| `/api/club/channels` | POST JSON `clubId` | `K60ClubGapContractTests.testChannelsContract` | pinned |
| `/api/club/events/proxy-enroll` | POST JSON `clubId, activityId, memberId` | `K60ClubGapContractTests.testProxyEnrollContract` | pinned |
| `/api/club/group-code` | POST JSON `activityId` | `K60ClubGapContractTests.testGroupCodeContract` | pinned |
| `/api/club/group-code/save` | POST JSON `activityId` | `K60ClubGapContractTests.testGroupCodeSaveContract` | pinned |
| `/api/club/join-requests/apply` | POST JSON `id, joinMessage` | `K60ClubGapContractTests.testJoinRequestsApplyContract`, `testApplyBodyCarriesClubIDAndJoinMessageValues` | pinned |
| `/api/club/lead/team-progress` | GET `activityId` | `K60ClubLeadContractTests.testTeamProgressIsGetWithActivityIDAndDecodesMPLeadFields` | pinned (decodes every MP `lead.*` field: exists, isLeader, leaderMemberId, status, chapterName, broadcast, arrived, meArrived, total, sessionEnded, freeEntry, current/nextChapterId, members with avatar, skipRequests) |
| `/api/club/lead/start` | POST form `activityId` | `K60ClubLeadContractTests.testStartIsPostFormWithActivityIDOnly` | pinned |
| `/api/club/lead/arrive` | POST form `activityId` (leader `PlayExperienceService`); POST urlencoded `activityId, latitude, longitude` (member `PlayerGapService.leadArrive`) | `K60ClubLeadContractTests.testArriveIsPostFormWithActivityIDOnly`, `testMemberArriveIsPostFormWithActivityLatitudeLongitude` | pinned; **gap → mp-journey** (see notes) |
| `/api/club/lead/broadcast` | POST form `activityId, text` (blank text not sent) | `K60ClubLeadContractTests.testBroadcastIsPostFormWithActivityIDAndText`, `testBroadcastWithoutTextIsNotSent` | pinned |
| `/api/club/lead/settle` | POST form `activityId` | `K60ClubLeadContractTests.testSettleIsPostFormWithActivityIDOnly` | pinned |
| `/api/club/lead/edit-ops` | POST JSON `activityId, startDate` | `K60ClubLeadContractTests.testEditOpsIsPostJSONWithActivityIDAndStartDate` | pinned |
| `/api/club/lead/unlock-chapter` | POST form `activityId, commandId, expectedChapterId, targetChapterId` (bare form refused) | `K60ClubLeadContractTests.testUnlockChapterIsPostFormWithFrozenCommandFields`, `testBareUnlockChapterIsRefusedBeforeTransport` | pinned |
| `/api/club/lead/unlock-chapter-receipt` | GET `activityId, commandId` | `K60ClubLeadContractTests.testUnlockChapterReceiptIsGetWithActivityAndCommandID` | pinned |
| `/api/club/lead/release-station` | POST form `activityId, memberId, nodeId` | `K60ClubLeadContractTests.testReleaseStationIsPostFormWithActivityMemberNode` | pinned |
| `/api/city-value/visits/services` | GET `regionId, boardId, seasonId, rulesReleaseId, south, west, north, east, datum, zoom, layers, limit, revision, mapWatermark, mapPage` | `K60CityValueContractTests.testServicesIsGetWithScopeAndMapPageQueryAndDecodesServiceReference` | pinned |
| `/api/city-value/visits/{id}` | GET (no query) | `K60CityValueContractTests.testVisitIsGetByIDWithoutQueryAndDecodesVisitFacts` | pinned |
| `/api/city-value/visits` | POST JSON `requestId, page{…15 scope/map keys}, pointId, poiId` | `K60CityValueContractTests.testBeginIsPostJSONWithRequestPagePointPoiAndDecodesBinding` | pinned (write: request shape + binding decode; behind `CityPlayerValueApproval`) |
| `/api/city-value/visits/feedback` | POST JSON `visitId, kind` + `reasonCode` (SKIP/EXIT) or `rating` (SERVICE_RATING) | `K60CityValueContractTests.testFeedbackIsPostJSONWithVisitKindAndReasonOrRating` | pinned |
| `/api/club/settings/notify-level` | GET `clubId` (club scope only) | `K60IMContractTests.testClubNotifyLevelReadIsGetWithClubIDAndDecodesConfiguredDefault`, `testClubNotifyLevelReadRefusesNonClubScopeBeforeTransport` | pinned (read; the POST save goes through `NativeChannelNotificationCommand` and is next slice) |

Slice notes:
- **Gap → mp-journey (`lead/arrive`, P0 candidate):** the MP sends `{activityId, latitude, longitude}` (`pages/play/index.js` ~5722; the server checks the 500 m gather radius). Native has two senders. The member path `PlayerGapService.leadArrive` (`LeadMemberActionsSection`) sends the coordinates and matches the MP. The fallback `actionButton(.arrive)` in `App/PlayExperienceView.swift` (~2172, used for the leader, or when `gapService` is nil) calls `PlayExperienceService.lead(.arrive)`, which sends only `activityId`. A leader check-in therefore goes without a location. Fix in the journey lane: route the leader's arrive through `leadArrive` with one approved fix too. This lane changes only tests, so the test pins today's shape and will need updating when that lands.
- The `ClubGapClient` rows read only the envelope (as in slice 1). No `data` decoder exists to drop a field.
- `PlayLeadProgress` already decodes every `lead.*` field the MP play page uses (`hud.topBanner` leadbar, `lead.ended`, `lead.freeEntry`, member avatars, skip requests). No Core model change in this slice.
- City-value fixtures are built to pass `CityPlayerValueServices.validate` and the scoped transport's exact route parser, so a renamed query key or body key fails the test.

## Slice 4 (11-29, run 4): friend pages, creator center + studio, club chat + calendar, external game — 20 paths

| path | method | test | status |
|---|---|---|---|
| `/api/friend/list` | GET `cursor, limit` | `K60FriendContractTests.testListIsGetWithCursorLimitAndDecodesFriendsGroupsAndCursor` | pinned (friend_remark → displayName, group_id, starred, has_more/next_cursor, groups) |
| `/api/friend/requests` | GET `cursor, limit` (+`review_cursor` for the review page) | `K60FriendContractTests.testRequestsIsGetWithCursorLimitAndDecodesIncomingOutgoingAndReviews`, `testRequestsReviewPageAddsReviewCursorOnly` | pinned |
| `/api/friend/directory/detail` | GET `peer_id` | `K60FriendContractTests.testDirectoryDetailIsGetWithPeerIDAndDecodesItemAndConversation` | pinned |
| `/api/friend/removal/receipt` | GET `peer_id, expected_version, request_id` | `K60FriendContractTests.testRemovalReceiptIsGetWithPeerVersionRequestIDAndDecodesOutcome` | pinned |
| `/api/creator/center` | POST multipart (no fields) | `K60CreatorContractTests.testCenterIsPostFormWithoutFieldsAndDecodesProfileMetricAndIncome` | pinned (applyStatus, profile.creatorName/bio, metric counts, recentIncome string + number amount) |
| `/api/creator/feedback` | GET `topicId, cursor, limit` | `K60CreatorContractTests.testFeedbackIsGetWithTopicCursorLimitAndDecodesItems` | pinned |
| `/api/creator/maintenance/tickets` | GET `topicId, status` | `K60CreatorContractTests.testTicketsIsGetWithTopicStatusAndDecodesTicketEvidence` | pinned |
| `/api/creator/maintenance/tickets` | POST JSON `requestId, topicId, title, note, feedbackIds` | `K60CreatorContractTests.testOpenTicketIsPostJSONWithRequestTopicTitleNoteFeedbackIDs` | pinned |
| `/api/creator/maintenance/tickets/{}` | GET (no query) | `K60CreatorContractTests.testTicketDetailIsGetByIDWithoutQuery` | pinned |
| `/api/creator/maintenance/tickets/{}/close` | POST JSON `requestId, expectedVersion, resolution, reason` | `K60CreatorContractTests.testCloseTicketIsPostJSONWithRequestVersionResolutionReason` | pinned |
| `/api/creator/maintenance/requests/{}` | GET (no query) | `K60CreatorContractTests.testOpenRequestReceiptIsGetByRequestIDAndDecodesAppliedTicket` | pinned |
| `/api/creator/analytics/post-game-outcome` | GET `cohortDate, windowDays, topicId` | `K60CreatorContractTests.testPostGameOutcomeIsGetWithCohortWindowTopicAndDecodesReport` | pinned (scope, cohort with null rate, metrics, repeatSignupV1, `CODE：…` basis trimmed) |
| `/api/club/chat` | POST JSON `id` (club id, never a conversation id; not sent while disabled) | `K60ClubSessionsContractTests.testClubChatIsPostJSONWithClubIDAndDecodesConversationID`, `testClubChatIsNotSentWhileDisabled` | pinned |
| `/api/club/calendar/sessions` | POST JSON `clubId, month` | `K60ClubSessionsContractTests.testCalendarSessionsIsPostJSONWithClubIDAndMonthAndDecodesSessions` | pinned (scope, truncated, updatedAt; per row activityId, topicId 0 → nil, name, date, start/end, state) |
| `/api/external-game/catalog` | GET `limit` (+`cursor` on the next page) | `K60ExternalGameContractTests.testCatalogIsGetWithLimitThenCursorAndDecodesApprovedFacts` | pinned |
| `/api/external-game/creator/summary` | GET (no query) | `K60ExternalGameContractTests.testCreatorSummaryIsGetWithoutQueryAndDecodesTotalsGatesAndConfigs` | pinned (read only; gates decode false) |
| `/api/external-game/entitlements/mine` | GET (no query) | `K60ExternalGameContractTests.testEntitlementsMineIsGetWithoutQueryAndDecodesOrders` | pinned (a row without `status` is dropped) |
| `/api/external-game/sessions/start` | POST JSON `gameId, nodeId, topicId, activityId` | `K60ExternalGameContractTests.testSessionsStartIsPostJSONWithGameNodeTopicActivityAndDecodesTicket` | pinned |
| `/api/external-game/nodes/{}/binding` | PUT JSON `gameId, minScore, requirePass`; DELETE (no body) | `K60ExternalGameContractTests.testNodeBindingIsPutJSONWithGameMinScoreRequirePassAndDeleteWithoutBody` | pinned |
| `/api/external-game/catalog/{}/monetization` | GET; PUT JSON `pricingMode, priceFen, trafficRewardMode, channelFeeBearer, requestId` | `K60ExternalGameContractTests.testMonetizationIsGetThenPutJSONWithPricingRewardBearerRequestID` | pinned (config only, FREE fixture; no payment is made) |

Slice notes:
- No MP page in `docs/mp-pages/` or `docs/port/` covers these screens (friend, creator studio, external game and the club calendar are native-only). Field names come from the Core models and their validators; each fixture passes the service's own checks, so a renamed key fails the test.
- No Core model change: no decoder drops a field that a screen shows.
- Not pinned, no Core sender (catalog strings only): `api/content-draft/{save,restore,list,delete,publish}` (the draft journal is local; `App/OwnerDraftFixtureHost.swift` is a fixture host), `api/free-explore/bundle/shelf` (`UnavailableBundleShelfClient` always throws `.unavailable`). They stay open until a sender exists.
- `api/external-game/orders` and `orders/{}/confirm-test` are money writes behind `ReleaseMoneyWriteSwitch`; not sent in this slice.
- 4 Swift traps checked by hand: no `await` inside `XCTAssert…`, no `hash`/`description`/`name` test properties, `OperationEndpointApproval` built with `try`, no `[Any]` equality.

## Slice 5 (11-29, run 5): roam private tools, club directory, activity reads + host cancel, coupons, favorites, feature flags — 23 paths

| path | method | test | status |
|---|---|---|---|
| `/api/capsules/list` | GET `limit` (+`beforeId` on the next page) | `K60RoamPrivateToolsContractTests.testCapsuleListIsGetWithLimitThenBeforeIDAndRedactsLockedContent` | pinned (id string or number, state, unlockAtMs → date, createdAtMs; body/photo only when OPEN; hasMore ⇔ nextBeforeId) |
| `/api/capsules/detail` | GET `id` | `K60RoamPrivateToolsContractTests.testCapsuleDetailIsGetWithIDAndDecodesOpenBody` | pinned (empty photoUrl → nil) |
| `/api/capsules/receipt` | GET `requestId` | `K60RoamPrivateToolsContractTests.testCapsuleReceiptIsGetWithRequestIDAndDecodesCapsule` | pinned |
| `/api/capsules/create` | POST JSON, ordered bytes `requestId, body, photoUrl, unlockDate` | `K60RoamPrivateToolsContractTests.testCapsuleCreateIsPostJSONWithOrderedRequestBodyPhotoUnlockDate` | pinned (write: request shape + LOCKED echo) |
| `/api/capsules/delete` | POST urlencoded `id` | `K60RoamPrivateToolsContractTests.testCapsuleDeleteIsPostFormWithIDAndRequiresDeletedEcho` | pinned |
| `/api/exploration-goals/list` | GET `limit` (+`beforeId`) | `K60RoamPrivateToolsContractTests.testGoalListIsGetWithLimitAndDecodesMPListFields` | pinned (MP list fields: target, metric, progress → pct, state, startDate, endDateExclusive; ACHIEVED commemoration) |
| `/api/exploration-goals/detail` | GET `id` | `K60RoamPrivateToolsContractTests.testGoalDetailIsGetWithIDAndKeepsMissingProgressUnknown` | pinned (missing progress stays nil; MP `item.pct >= 0` hides the bar) |
| `/api/exploration-goals/receipt` | GET `requestId` | `K60RoamPrivateToolsContractTests.testGoalReceiptIsGetWithRequestIDAndMustEchoTheDraft` | pinned |
| `/api/exploration-goals/create` | POST JSON, ordered bytes `requestId, metric, target, startDate, endDateExclusive` | `K60RoamPrivateToolsContractTests.testGoalCreateIsPostJSONWithOrderedRequestMetricTargetDates` | pinned |
| `/api/exploration-goals/cancel` | POST urlencoded `id` | `K60RoamPrivateToolsContractTests.testGoalCancelIsPostFormWithIDAndRequiresCancelledEcho` | pinned |
| `/api/exploration-anniversary` | GET `limit, month, day` | `K60RoamPrivateToolsContractTests.testAnniversaryIsGetWithLimitMonthDayAndDecodesMemories` | pinned (month/day/referenceYear/asOfMs; memory id, topicId, title, completedAt → minute text, year, yearsAgo) |
| `/api/club/home` | POST JSON `{}` | `K60ClubDirectoryContractTests.testHomeIsPostJSONWithEmptyBodyAndDecodesFourSections` | pinned (owned/joined/nearby/events; event id, title, cover, clubId) |
| `/api/club/my` | POST JSON `{}` | `K60ClubDirectoryContractTests.testMyIsPostJSONWithEmptyBodyAndDecodesOwnedWithReviewStatus` | pinned (owner review `status`) |
| `/api/club/list` | POST JSON `name` (omitted when blank) | `K60ClubDirectoryContractTests.testListIsPostJSONWithOptionalNameAndDecodesRows` | pinned |
| `/api/club/detail` | POST JSON `id` | `K60ClubDirectoryContractTests.testDetailIsPostJSONWithIDAndDecodesMPDetailFields` | pinned (MP club detail: cover, logo, description, city, leader, activityPrefs, memberCount, joinPolicy, myJoinStatus + trimmed review reason, welcomeNote, memberPostAllowed, prioritySignupEnabled, pendingJoinRequestCount 0, viewerCanGovern, member discount price/text) |
| `/api/club/members` | POST JSON `clubId` (only when joined/owner) | `K60ClubDirectoryContractTests.testMembersIsPostJSONWithClubIDAndDecodesMemberStrip` | pinned (memberId, nickname trimmed, avatar, levelId > 0, joinTime hidden for the owner, role 1 = admin, isOwner) |
| `/api/activity/list` | POST multipart `is_my, pageNum, pageSize` (+`keyword` when not blank) | `K60ActivityContractTests.testListIsPostFormWithIsMyPageKeywordAndDecodesRows`, `testListWithoutKeywordSendsNoKeywordField` | pinned (wire `minAmout`, imgUrl, string latitude, topicId string, sysCategoryList names, clubName, statusLabel, isLiked, distance) |
| `/api/activity/info` | POST multipart `id` | `K60ActivityContractTests.testInfoIsPostFormWithIDAndDecodesDetailTicketsPeopleReviews`, `testInfoClubGateAndCancelledEnvelopeDecode` | pinned (tickets with meetingPoint/child ages/sold out, host + registrants + registrationCount, rating/commentCount, memberTemplateList, organizer shop, merchantClosed; club gate; ACTIVITY_CANCELLED) |
| `/api/activity/cancel_preview` | POST JSON `id` (+`scope: MERCHANT` only in the merchant flow) | `K60ActivityContractTests.testCancelPreviewIsPostJSONWithIDOnlyAndDecodesPaidPlayers`, `testCancelPreviewMerchantScopeAddsScopeField` | pinned (read; paidPlayers, refusal msg) |
| `/api/activity/cancel` | POST JSON `id, reason` (trimmed) | `K60ActivityContractTests.testCancelStaysBehindHostCancelRefundSwitchThenPostsIDAndReason` | pinned (money: request shape only; `.disabled` and nothing sent while `hostCancelRefund` is off; switch opened in-test only) |
| `/api/coupon/myrecvlist` | POST multipart `keyword` (no fields without one) | `K60AccountCollectionContractTests.testMyReceivedCouponsIsPostFormWithKeywordAndDecodesCouponFields`, `testMyReceivedCouponsWithoutKeywordSendsNoFields` | pinned (couponId, useStatus, couponName, description → note fallback, getTime/useTime/start/end, shop name/address, literal 0 latitude kept, string latitude dropped) |
| `/api/creativesquare/list` | POST multipart `favorite_only, pageNum, pageSize` | `K60AccountCollectionContractTests.testFavoritePostsIsPostFormWithFavoriteOnlyPageAndDecodesLegacyRows` | pinned (legacy row: memberId, contents, pics split, address, likeNum, commentCount 0, isLiked, isBookmarked, nickname/avatar, club, createTime) |
| `/api/config/features` | POST multipart (no fields) | `K60AccountCollectionContractTests.testConfigFeaturesIsPostFormWithoutFieldsAndReadsLiteralTrueFlagsAndFilingNumber` | pinned (only literal `true` opens community read/write; aigcFilingNo trimmed) |

Slice notes:
- 23 rows, one per path. `api/config/features` shares the collection test file because `SquareService` sends it next to the favorites read.
- MP checked: `docs/mp-pages/subpackageTools/exploration-goals/index.md` (list fields and the hidden bar when the count is missing) and `docs/mp-pages/pages/club/detail/index.md` (hero, join review reason, welcome note, member strip). Every field those pages show is already decoded, so no Core model change in this slice.
- Money: `api/activity/cancel` is a host-cancel refund. The test proves it is not sent while `ReleaseMoneyWriteSwitch` is closed, then opens `hostCancelRefund` inside the test only to pin the body, and resets it in `defer`. No switch default changed.
- Prices in the activity fixtures are whole numbers on purpose: `JSONDecoder` may decode `19.9` into a `Decimal` through `Double` on some Foundation versions, which would make the test flaky.
- 4 Swift traps checked by hand: no `await` inside `XCTAssert…` (every awaited value goes into a `let` first), no `hash`/`description`/`name` test properties, no `OperationEndpointApproval` built here, no `[Any]` equality (JSON bodies are compared by key set and cast values).

## Slice 6 (11-29, run 6): discovery reads, play-guide articles, push-token shape, badge wall, points ledger + cart, comment delete, square composer workspace (community v1 + legacy) — 24 paths

| path | method | test | status |
|---|---|---|---|
| `/api/common/banner` | POST multipart `showType=1, linkType=0` | `K60DiscoveryLedgerContractTests.testBannerIsPostFormWithShowTypeAndLinkTypeAndDecodesLinkTargets` | pinned (id, picUrl, contents, dataId; linkType 3 → activity, 4 → topic, H5 links ignored) |
| `/api/category/list` | POST multipart `parentid=0` (+`type`) | `K60DiscoveryLedgerContractTests.testCategoryListIsPostFormWithParentIDAndOptionalTypeAndDecodesNames` | pinned (categoryName → name fallback, type, icon) |
| `/api/common/dict` | POST multipart `dictType` | `K60DiscoveryLedgerContractTests.testDictIsPostFormWithDictTypeAndKeepsServerValueLabelOrder` | pinned (string code "200" accepted; dictValue/dictLabel order kept; lossless minutes) |
| `/api/common/infomation_list` | POST multipart `pageNum=1, pageSize=10` | `K60DiscoveryLedgerContractTests.testInformationListIsPostFormWithFirstPageOfTenAndDropsUnusableRows` | pinned (MP infomation: title, subtitle → summary, contents, createTime; PG-085 unusable rows dropped) |
| `/api/common/infomation_detail` | POST multipart `id` | `K60DiscoveryLedgerContractTests.testInformationDetailIsPostFormWithIDAndDecodesMetaLineAndRemovedArticle` | pinned (detail meta createTime; success without data = removed article) |
| `/api/device/push-token` | POST JSON sorted `bundleId, environment, token` | `K60DiscoveryLedgerContractTests.testPushTokenUploadIsPostJSONWithSortedBundleEnvironmentTokenAndStaysGated` | pinned (request shape only; 64 lowercase hex; SANDBOX/PRODUCTION only; `deliverableRequest` nil while the composition refuses it) |
| `/api/badge/wall-v2` | POST JSON `{}` | `K60DiscoveryLedgerContractTests.testBadgeWallIsPostJSONEmptyObjectAndDecodesIdentityCards` | pinned (badgeCode, badgeName, nameEn, statement, iconUrl, category, unlockHint, unlocked 1/false, unlockTime; then `api/medal/wall`) |
| `/api/balance/list` | POST multipart `change_type` only (no paging) | `K60DiscoveryLedgerContractTests.testBalanceListIsPostFormWithOnlyChangeTypeAndDecodesLedgerRows` | pinned (read; string amounts, changeType/eventType/eventId, reason, createTime, currency, signed text) |
| `/api/cart/list` | POST multipart (no fields) | `K60DiscoveryLedgerContractTests.testCartListIsPostFormWithoutFieldsAndDecodesCartRows` | pinned (read; id, productId, skuId, quantity, names, price, subtotal) |
| `/api/cart/settlement` | POST multipart `cartids` (comma list) | `K60DiscoveryLedgerContractTests.testCartSettlementIsPostFormWithCommaCartIDsAndDecodesPreviewWithMaskedPhone` | pinned (read preview; amounts, requiredPoints rounded up, enough points, address id + masked phone only) |
| `/api/comment/delete` | POST urlencoded `id` | `K60DiscoveryLedgerContractTests.testCommentDeleteIsPostURLEncodedWithIDOnly` | pinned (MP square detail A-04 delete; ok message kept) |
| `/api/v1/community/guidelines/active` | GET, no body | `K60CommunityWorkspaceContractTests.testGuidelineActiveIsGetWithoutBodyAndKeepsIDAndRawRules` | pinned |
| `/api/v1/community/drafts` | GET `limit=30` (+`cursor`) | `K60CommunityWorkspaceContractTests.testDraftsIsGetWithLimitAndCursorAndDecodesDraftPosts` | pinned (id, version, lifecycle, authorId, nextCursor) |
| `/api/v1/community/posts/{id}/revisions` | GET | `K60CommunityWorkspaceContractTests.testRevisionsIsGetOnPostPathAndReturnsTheRevisionArray` | pinned |
| `/api/v1/community/reference-options/{type}` | GET `limit=30` | `K60CommunityWorkspaceContractTests.testReferenceOptionsIsGetWithLimitAndDecodesNameAndEitherCityCodeSpelling` | pinned (id, name, city_code/cityCode; unknown type not sent) |
| `/api/v1/community/posts/{id}` | GET / PATCH JSON (+`expectedVersion`) | `K60CommunityWorkspaceContractTests.testCommunityPostDetailIsGetAndDecodesVersionLifecycleAuthor`, `testDraftUpdateIsPatchOnPostPathWithExpectedVersion` | pinned (post/media/references → editable draft) |
| `/api/creativesquare/info` | POST multipart `id` | `K60CommunityWorkspaceContractTests.testLegacyInfoIsPostFormWithIDAndOnlyAcceptsApprovedRows` | pinned (memberId, contents, `;` pics, address, dataId/dataType; status ≠ 1 refused) |
| `/api/creativesquare/action` | POST multipart create `contents, pics, address, request_id, data_id, data_type`; edit `contents, id, data_id, data_type` | `K60CommunityWorkspaceContractTests.testLegacyActionCreateIsPostFormWithContentsPicsAddressRequestAndReference`, `testLegacyActionEditSendsOnlyIDContentsAndReference` | pinned (data.lifecycle read back) |
| `/api/common/uploadOSS` | POST multipart `file` (+`bizType=COMMUNITY_POST`) | `K60CommunityWorkspaceContractTests.testUploadOSSIsPostMultipartFileWithCommunityProofAndDecodesReceipt` | pinned (url, byteSize, mimeType, uploadReceipt → hasProof) |
| `/api/v1/community/guidelines/ack` | POST JSON `guidelineVersionId, requestId, scene` | `K60CommunityWorkspaceContractTests.testGuidelineAckIsPostJSONWithVersionRequestIDAndScene` | pinned |
| `/api/v1/community/media/register` | POST JSON `uploadRequestId, mediaType, objectKey, uploadReceipt, mimeType, byteSize` | `K60CommunityWorkspaceContractTests.testCreateRegistersMediaThenPostsJSONWithEveryComposerField` | pinned (data.id → mediaIds) |
| `/api/v1/community/posts` | POST JSON, 18 composer keys (no `expectedVersion`) | `K60CommunityWorkspaceContractTests.testCreateRegistersMediaThenPostsJSONWithEveryComposerField` | pinned (null communityId, ROUTE_DISCOVERY, CITY precision, references PUBLIC_SAFE) |
| `/api/v1/community/posts/{id}/publish` | POST JSON `expectedVersion, requestId` | `K60CommunityWorkspaceContractTests.testPublishIsPostJSONWithExpectedVersionAndRequestID` | pinned |
| `/api/v1/community/posts/{id}/location` | DELETE JSON `expectedVersion, requestId` | `K60CommunityWorkspaceContractTests.testLocationWithdrawIsDeleteJSONWithExpectedVersionAndPrefixedRequestID` | pinned (`location-withdraw-` prefix required, else not sent) |

Slice notes:
- 24 rows, one per path (`posts/{id}` covers GET and PATCH). `api/v1/community/*` counts as `c` (first segment after `/api/v1/`), so it is this lane's slice.
- MP checked: `docs/mp-pages/subpackageA/pages/infomation/index.md` (title, description, unusable rows hidden), `pages/square/detail/index.md` (A-04 own-comment delete), `subpackageP3/pages/badge-wall/index/index.md` (iconUrl, name, locked/condition). Every field those pages show is already decoded, so no Core model change in this slice.
- Money: `api/balance/list`, `api/cart/list` and `api/cart/settlement` are reads (settlement is a points preview; no order is created). `api/device/push-token` is shape only and stays undeliverable while the reviewed catalog refuses it. No switch default changed.
- 4 Swift traps checked by hand: no `await` inside `XCTAssert…`, no `hash`/`description`/`name` test properties, no `OperationEndpointApproval` built here, JSON bodies compared by key set and cast values (no `[Any]` equality).

## Slice 7 (11-29): friend writes + invites, square social routes, 27 paths

| path | method | test | status |
|---|---|---|---|
| `/api/friend/request` | POST JSON `peer_id, request_id, msg` (+`source_type, source_id`) | `K60FriendInviteContractTests.testFriendRequestIsPostWithMessageAndChannelSourceAndDecodesPendingReview` | pinned (PENDING_REVIEW receipt + review id/state/msg/expires_at_ms; payload_hash = original intent proof) |
| `/api/friend/accept` | POST JSON `peer_id, request_id, msg, expected_version` | `K60FriendInviteContractTests.testFriendAcceptIsPostWithExpectedVersionAndDecodesFriendConversation` | pinned (relationship state 1, version, conversation_id) |
| `/api/friend/cancel` | POST JSON `peer_id, request_id, msg, expected_version, review_id` | `K60FriendInviteContractTests.testFriendCancelIsPostWithReviewIDAndDecodesCancelledReview` | pinned (CANCELLED review id must match) |
| `/api/friend/remark` | POST JSON `peer_id, request_id, expected_version, expected_friend_version, remark, starred` | `K60FriendInviteContractTests.testFriendRemarkIsPostWithRemarkStarAndVersionsAndDecodesCurrent` | pinned (current remark/starred/group_id/version; payload_hash = fingerprint) |
| `/api/friend/remove` | POST JSON `peer_id, expected_version, request_id` | `K60FriendInviteContractTests.testFriendRemoveIsPostWithPeerVersionRequestIDAndDecodesRemovedVersion` | pinned (REMOVED, removed_version = expected + 1) |
| `/api/friend/directory` | GET `section, starred, limit=50` (+`cursor`, `group_id`) | `K60FriendInviteContractTests.testFriendDirectoryIsGetWithSectionStarredLimitCursorAndDecodesCountsGroupsRows` | pinned (revision, counts all/recent/together, groups, rows, display name = remark) |
| `/api/friend/channel-invite/picker` | GET `channel_id, section` (+`cursor`) | `K60FriendInviteContractTests.testChannelInvitePickerIsGetWithChannelSectionAndDecodesDirectoryAndMembership` | pinned (channel/guild ids, guild_kind, name, already_member) |
| `/api/friend/channel-invite/batch` | GET `channel_id, request_id` | `K60FriendInviteContractTests.testChannelInviteBatchIsGetWithChannelAndRequestIDAndDecodesTallies` | pinned (invited/joined/pending/closed, per-invite state + friend) |
| `/api/friend/channel-invite/notice` | GET `invite_id` | `K60FriendInviteContractTests.testChannelInviteNoticeIsGetWithInviteIDAndDecodesTheSameBatch` | pinned (joined-notice mode only) |
| `/api/friend/channel-invite/landing` | GET `invite_id` | `K60FriendInviteContractTests.testChannelInviteLandingIsGetWithInviteIDAndDecodesSpaceRulesAndJoinState` | pinned (space name, rules key/hash/title/body/required/accepted, join_state) |
| `/api/friend/channel-invite/mine` | GET `before` | `K60FriendInviteContractTests.testChannelInviteMineIsGetWithBeforeAndDecodesRowsAndNextBefore` | pinned |
| `/api/friend/channel-invite/receipt` | GET `request_id` | `K60FriendInviteContractTests.testChannelInviteReceiptIsGetWithRequestIDOnlyAndDecodesOutcome` | pinned |
| `/api/friend/channel-invite/command` | POST JSON `action, object_id, request_id, peers, message, accepted` | `K60FriendInviteContractTests.testChannelInviteCommandIsPostJSONWithSortedPeersAndDecodesApplied` | pinned (peers sorted by id; payload_hash = proof) |
| `/api/friend/team-invite/picker` | GET `team_id, section` (+`cursor`) | `K60FriendInviteContractTests.testTeamInvitePickerIsGetWithTeamSectionAndDecodesDirectoryAndTeamName` | pinned |
| `/api/friend/team-invite/landing` | GET `offer_id` (lowercase UUID) | `K60FriendInviteContractTests.testTeamInviteLandingIsGetWithOfferIDAndDecodesInviterStateAndJoinMode` | pinned (state, recipient, inviter, can_act, join_mode) |
| `/api/friend/team-invite/mine` | GET `before` | `K60FriendInviteContractTests.testTeamInviteMineIsGetWithBeforeAndDecodesSentOffers` | pinned (sent offer has no inviter) |
| `/api/friend/channel-invite` | (prefix) | `K60FriendInviteContractTests.testBareInvitePrefixesAreNotRoutes` | pinned (prefix, not a route: never admitted, not in the approval) |
| `/api/friend/team-invite` | (prefix) | `K60FriendInviteContractTests.testBareInvitePrefixesAreNotRoutes` | pinned (prefix, not a route) |
| `/api/comment/list` | POST multipart `owner_type=3, owner_id, pageNum, pageSize` | `K60SquareSocialContractTests.testCommentListIsPostFormWithOwnerTypeThreeOwnerPageAndDecodesRows` | pinned (memberNickname, memberAvatar, contents, imgArr, likeCount unknown stays nil, isLiked, createTime, reply_id → parent) |
| `/api/comment/add` | POST multipart `owner_type, owner_id, rating, contents, reply_id, requestId` | `K60SquareSocialContractTests.testCommentAddIsPostFormWithOwnerRatingContentsReplyAndRequestID` | pinned (sender `RoamPlaceCommentClient`, owner type 4; refusal keeps msg) |
| `/api/comment/like` | POST multipart `id` | `K60SquareSocialContractTests.testCommentLikeIsPostFormWithIDOnlyAndAcknowledgesCode200` | pinned (real `SocialActionRequestBuilder` request through the recorder; `SquareCommunityActionAccess.receipt` ack) |
| `/api/comment/report` | POST multipart `id, reason` | `K60SquareSocialContractTests.testCommentReportIsPostFormWithIDAndReasonAndKeepsServerMessage` | pinned (`UGCContentSafetyHTTPService`; msg kept) |
| `/api/creativesquare/like` | POST multipart `id, type=1` | `K60SquareSocialContractTests.testPostLikeIsPostFormWithIDAndTypeOneAndAcknowledgesCode200` | pinned (builder + receipt, as comment like) |
| `/api/creativesquare/report` | POST multipart `id, reason` | `K60SquareSocialContractTests.testPostReportIsPostFormWithIDAndReasonAndSurfacesRefusal` | pinned (refusal → `serverRejected(msg)`) |
| `/api/creativesquare/bookmark` | POST multipart `id, bookmark=0, request_id` | `K60SquareSocialContractTests.testBookmarkRemovalIsPostFormWithIDBookmarkZeroRequestIDAndRereadsInfo` | pinned (info → info → bookmark → info read-back, journal cleared) |
| `/api/creativesquare/delete` | POST multipart `id`, then list `is_my=1, pageNum, pageSize` | `K60SquareSocialContractTests.testPostDeleteIsPostFormWithIDThenRereadsOwnListWithIsMy` | pinned (non-author never sent) |
| `/api/agreement/get` | (not sent) | `K60SquareSocialContractTests.testAgreementGetStaysHiddenAndUncataloged` | pinned (hidden: no catalog mark, never admitted; bundled legal reader) |

Slice notes:
- 27 rows. 16 friend paths (`NativeFriendService`, `NativeFriendMetadataService`, `NativeFriendRemovalService`, `NativeFriendDirectoryService`, `NativeFriendChannelInviteService`, `NativeFriendTeamInviteService`), 2 bare prefixes, 8 square social paths, 1 hidden route.
- MP checked: `docs/mp-pages/pages/square/detail/index.md` (like, bookmark, comment list/like/report/delete, report reasons). Every field the page shows (memberNickname, formattedCreateTime source `createTime`, contents, avatar, images) is already decoded, so no Core model change.
- `api/comment/like` and `api/creativesquare/like` have no transport-owning sender outside `SquareCommunityActionAccess` (which needs a write grant and a reviewed snapshot), so the test sends the real builder's request through the recorder and decodes the ack with the real `receipt(data:status:)`.
- No money writes in this slice. No switch default changed.
- 4 Swift traps checked by hand: no `await` inside `XCTAssert…`, no `hash`/`description`/`name` test properties (`revisionHex`, `ruleHex`, `proofHex`, `squareToken`), `OperationEndpointApproval` built only in `throws` helpers with `try`, JSON compared by key set and cast values.

## Slice 8 (11-29): CITY game territory, season, player read, game loop and dice, 22 paths

| path | method | test | status |
|---|---|---|---|
| `/api/city-game/territory/map` | GET `regionId, bbox, zoom` / `minLat, minLng, maxLat, maxLng` | `K60CityTerritoryContractTests.testTerritoryMapIsGetWithRegionBBoxZoomAndDecodesHeldAndFoggedTiles`, `testTerritoryMapBoundsIsGetWithFourSixDecimalCornersOnly` | pinned (held tile: tier, lvl, holder, protectedUntil, title, poiId, invested, baseYield, multiplier, district name, deed serial; fogged tile; districts colour slot) |
| `/api/city-game/territory/points` | GET (no query) | `K60CityTerritoryContractTests.testPointsIsGetWithoutQueryAndDecodesTheHUD` | pinned (balance, pending, season earned/spent, holdings/limit; currency POINTS) |
| `/api/city-game/territory/claim/quote` | POST JSON `propertyId, lat, lng, hAcc, poiId` | `K60CityTerritoryContractTests.testClaimQuoteIsPostJSONWithPropertyFixAndPOIAndDecodesPrice` | pinned (quoteId/hash, cost = price, protectionHours, expiresAt, version) |
| `/api/city-game/territory/claim/command` | POST JSON `requestId, propertyId, quoteId, quoteHash, expectedVersion, evidence{…}` | `K60CityTerritoryContractTests.testClaimCommandIsPostJSONWithRequestQuoteVersionAndEvidenceAndDecodesProperty` | pinned (points write, shape only; outcome → applied, property, balance) |
| `/api/city-game/territory/upgrade/quote` | POST JSON `propertyId, territoryId` | `K60CityTerritoryContractTests.testUpgradeQuoteIsPostJSONWithTerritoryIDAndDecodesTargetLevel` | pinned (toLevel, cost, ISO expiresAt) |
| `/api/city-game/territory/upgrade/command` | POST JSON (shared command body) | `K60CityTerritoryContractTests.testUpgradeCommandIsPostJSONWithTheSharedCommandBodyAndDecodesUpgraded` | pinned |
| `/api/city-game/territory/challenge/quote` | POST JSON `propertyId, lat, lng, hAcc, territoryId` | `K60CityTerritoryContractTests.testChallengeQuoteIsPostJSONWithTerritoryIDAndDecodesFeeDCAndTask` | pinned (fee = price, dc, on-site task) |
| `/api/city-game/territory/challenge/command` | POST JSON (shared command body) | `K60CityTerritoryContractTests.testChallengeCommandIsPostJSONAndDecodesD20RollModsAndFeeSplit` | pinned (roll, nat, map-form mods, dc, total, feeSplit.defenderComp, reasons) |
| `/api/city-game/territory/scout` | POST JSON `requestId, propertyId, territoryId, expectedVersion` | `K60CityTerritoryContractTests.testScoutIsPostJSONWithPropertyAndTerritoryIDAndDecodesDC` | pinned (territoryId mirrors propertyId) |
| `/api/city-game/territory/shield` | POST JSON `requestId, propertyId, territoryId` (no version when absent) | `K60CityTerritoryContractTests.testShieldIsPostJSONWithoutVersionWhenAbsentAndDecodesShieldUntil` | pinned (shieldUntil millis, protectedUntil ISO, cost, balance) |
| `/api/city-game/territory/revenue` | GET `cursor, day` | `K60CityTerritoryContractTests.testRevenueIsGetWithCursorAndDayAndDecodesRentEventsAndCaps` | pinned (events: visitor, base, multipliers, granted, capReason, state; today pending/available, threshold, nextCursor) |
| `/api/city-game/season/current` | GET `regionId` (lease region) | `K60CityTerritoryContractTests.testSeasonCurrentIsGetWithLeaseRegionAndDecodesDayRankAndHoldings` | pinned (`day` → seasonDay, start/end/freeze, score, rank, participants, holdings) |
| `/api/city-game/season/leaderboard` | GET `scope, seasonId, around=me` | `K60CityTerritoryContractTests.testSeasonLeaderboardIsGetWithScopeSeasonAroundMeAndDecodesTopAndWindow` | pinned (`entries`/`aroundMe` aliases, rows de-duplicated by rank) |
| `/api/city-game/current` | GET `regionId` | `K60CityGameLoopContractTests.testCurrentIsGetWithRegionOnlyAndDecodesTheBoard` | pinned (`CityPlayerReader`; board tuple, lifecycle, title, revision) |
| `/api/city-game/participation` | GET `regionId, boardId, seasonId, rulesReleaseId, revision` | `K60CityGameLoopContractTests.testParticipationIsGetWithBoardTupleAndDecodesMembership` | pinned (JOINED, participationId, membershipVersion) |
| `/api/city-game/points` | GET `regionId, boardId, seasonId, rulesReleaseId, revision` | `K60CityGameLoopContractTests.testPointsIsGetWithBoardTupleAndDecodesCompletePointList` | pinned (complete list: pointId, title, lat/lng, mine) |
| `/api/city-game/game/snapshot` | GET `boardId` | `K60CityGameLoopContractTests.testGameSnapshotIsGetWithBoardIDAndDecodesRulesPropertiesPointsAndTeam` | pinned (rules, properties, memberPoints, team; validates against the read) |
| `/api/city-game/game/deltas` | GET `boardId, seasonId, after` | `K60CityGameLoopContractTests.testGameDeltasIsGetWithBoardSeasonAfterAndDecodesEvents` | pinned |
| `/api/city-game/game/quote` | POST JSON `action, boardId, targetId` | `K60CityGameLoopContractTests.testGameQuoteIsPostJSONWithActionBoardTargetOnlyAndDecodesPayerAndCost` | pinned (payer, memberPointsCost, actionCost, beneficiaries, expiry) |
| `/api/city-game/game/action` | POST JSON `action, boardId, participationId, targetId, roundSeq, expectedVersion, requestId` | `K60CityGameLoopContractTests.testGameActionIsPostJSONWithCanonicalIntentBodyAndDecodesServerFace` | pinned (canonical bytes; no cost/dice in body; server diceFace) |
| `/api/city-game/dice/roll` | POST JSON `requestId, boardId, regionId, expectedVersion` | `K60CityGameLoopContractTests.testDiceRollIsPostJSONWithRequestBoardRegionVersionAndDecodesMove` | pinned (face, positions, landed property, replay flag) |
| `/api/city-game/dice/audit` | GET `boardId, regionId, limit` | `K60CityGameLoopContractTests.testDiceAuditIsGetWithBoardRegionLimitAndDecodesRolls` | pinned (per-roll ticket/weight, units, board version, rolledAt) |

Slice notes:
- 22 rows. Senders: `CityMonopolyService` (13), `CityPlayerReader` (3), `CityGameHTTPService` (6). Hosts are `*.example.test`, tokens are dummies.
- MP checked: there is no MP page for the CITY game (native-only feature; `docs/mp-pages/` has no city-game spec, `docs/port/strings/mp-r3-roam.json` has only strings). Fields follow CITY-MONOPOLY-SPEC §6.2 as decoded today, so no Core model change.
- Money: every price here is member points under the one-currency ruling (no wallet, no city coin), so these are game writes, not money writes. Request shape only; no switch default changed.
- 4 Swift traps checked by hand: no `await` inside `XCTAssert…` (async results bound to `let` first), no `hash`/`description`/`name` test properties (`fixedRequestID`, `rulesHex`, `mapJSON`), no `OperationEndpointApproval` built, JSON compared by key set and cast values (no `[Any]` equality).

## Slice 9 (11-29): CITY rules, action budget, team participation, tasks, arrival evidence, history, fairness, ordered map, acquisition, property — 24 paths (+1 deferred-merchant)

| path | method | test | status |
|---|---|---|---|
| `/api/city-game/neutral-tasks/state` | GET `regionId` | `K60CityTaskEvidenceContractTests.testNeutralStateIsGetWithRegionOnlyAndDecodesBindingAndTasks` | pinned (status, writeApproved, binding releaseId/title/rules.roundId, teamId, teamVersion, sessionId, arrivalProof, pointsEffect, task id/status/title/question/options/maxAttempts/pointReward) |
| `/api/city-game/neutral-tasks/command` | POST JSON `requestId, regionId, kind, releaseId, contentHash, teamId, expectedTeamVersion, taskId, expectedVersion` | `K60CityTaskEvidenceContractTests.testNeutralCommandIsPostJSONWithAcceptKeySetOnly` | pinned (ACCEPT shape; SUBMIT adds `instanceId, optionId` on the same route) |
| `/api/city-game/neutral-tasks/request/{requestId}` | GET (no query) | `K60CityTaskEvidenceContractTests.testNeutralRequestReceiptIsGetByRequestIDAndDecodesOriginalTask` | pinned (requestId, succeeded, task status/version/attempts/instanceId/acceptedAt) |
| `/api/city-game/onsite-tasks/state` | GET `regionId` | `K60CityTaskEvidenceContractTests.testOnsiteStateIsGetWithRegionOnlyAndDecodesEvidenceBoundTask` | pinned (memberId, teamVersion, arrivalProof, effectsStatus, task eligibility/canAct, definition pointId/title/options, evidence id/merchantId/placeId/assurance/expiresAt) |
| `/api/city-game/onsite-tasks/command` | POST JSON `requestId, regionId, kind, releaseId, contentHash, teamId, expectedTeamVersion, taskId, evidenceId, expectedVersion` | `K60CityTaskEvidenceContractTests.testOnsiteCommandIsPostJSONWithAcceptKeySetIncludingEvidenceID` | pinned (ACCEPT shape) |
| `/api/city-game/onsite-tasks/request/{requestId}` | GET (no query) | `K60CityTaskEvidenceContractTests.testOnsiteRequestReceiptIsGetByRequestIDAndDecodesOriginalResult` | pinned (result id/acceptRequestId/outcome/attemptNumber/evidenceId/effectsStatus) |
| `/api/city-game/onsite-tasks/result/{resultId}` | GET (no query) | `K60CityTaskEvidenceContractTests.testOnsiteResultIsGetByServerResultIDAndDecodesNotExecutedResult` | pinned (resultId, instanceId, taskId, outcome, pointId, merchantId, placeId, arrivalAssurance, evidenceExpiresAt, verifier) |
| `/api/city-game/arrival-evidence/state` | GET `regionId` | `K60CityTaskEvidenceContractTests.testArrivalStateIsGetWithRegionOnlyAndDecodesIssuablePoint` | pinned (READY, teamId/version, point id/title/availability/merchantId/placeId/canIssue, rules assuranceReason/placeRef/challengeTtlSeconds/maxChallenges) |
| `/api/city-game/arrival-evidence/command` | POST JSON `requestId, kind, regionId, teamId, pointId, releaseId, contentHash, expectedTeamVersion, expectedVersion` | `K60CityTaskEvidenceContractTests.testArrivalCommandIsPostJSONWithIssueKeySetOnly` | pinned (ISSUE shape) |
| `/api/city-game/arrival-evidence/request/{requestId}` | GET (no query) | `K60CityTaskEvidenceContractTests.testArrivalRequestReceiptIsGetByRequestIDAndDecodesChallengeAndDisplayCode` | pinned (displayCode, challenge id/state/pointTitle/expiresAt/merchantId/version/ordinal) |
| `/api/city-game/arrival-evidence/evidence/{evidenceId}` | GET (no query) | `K60CityTaskEvidenceContractTests.testArrivalEvidenceIsGetByServerEvidenceIDAndDecodesMerchantAttestedProof` | pinned (evidenceId, challengeId, assurance, reason, reviewer role/member, timeStatus, createdAt, expiresAt, merchantId) |
| `/api/city-game/player-rules` | GET `gameId, regionId, boardId, seasonId, rulesReleaseId, rulesHash, revision, membership` (+`participationId, membershipVersion` when JOINED) | `K60CityParticipationBudgetContractTests.testPlayerRulesIsGetWithBoardTupleAndMembershipAndDecodesPublishedSections`, `testPlayerRulesJoinedAddsParticipationIdentityAndDecodesEligibility` | pinned (`CityPlayerRulesClient`; contract, releaseId, board, 14 sections, rules text, pointCost unit, eligibility status/teamId/teamVersion/sessionId/memberCount, grantsAction/grantsParticipation false) |
| `/api/city-game/action-budget/state` | GET `regionId` | `K60CityParticipationBudgetContractTests.testActionBudgetStateIsGetWithRegionOnlyAndDecodesUnitsRulesAndDice` | pinned (`CityActionBudgetReader`; binding, teamId, sessionId, versions, used/remaining units, rollCount, rules unit/totalUnits/rollCost, dice faces/weights, pointsEffect) |
| `/api/city-game/action-budget/command` | POST JSON `kind, requestId, regionId, teamId, contentHash, expectedTeamVersion, releaseId, expectedVersion` | `K60CityParticipationBudgetContractTests.testActionBudgetCommandIsPostJSONWithRollIntentOnlyAndDecodesServerResult` | pinned (`CityActionBudgetRecovery`; ROLL, no dice/cost in body; result rollNumber, budgetVersion, cost/before/after units, face, effectsStatus, verifier) |
| `/api/city-game/team-participation/state` | GET `regionId` | `K60CityParticipationBudgetContractTests.testParticipationStateIsGetWithRegionOnlyAndDecodesBindingTeamAndSession` | pinned (`CityParticipationStateReader`; JOINED, writeApproved, pointsStatus, binding, team id/version/state/counts, session id/state) |
| `/api/city-game/team-participation/invite` | GET `regionId, code` | `K60CityParticipationBudgetContractTests.testParticipationInviteIsGetWithRegionAndCodeAndDecodesPublicBindingOnly` | pinned (teamId, version, memberCount, binding regionId/seasonId/joinPolicy) |
| `/api/city-game/team-participation/command` | POST JSON `kind, requestId, regionId, releaseId, contentHash, expectedVersion, teamId, inviteCode` (CREATE omits `teamId, inviteCode`) | `K60CityParticipationBudgetContractTests.testParticipationJoinCommandIsPostJSONWithInviteIntentAndDecodesCompleteReceipt`, `testParticipationCreateCommandOmitsTeamAndInviteKeys` | pinned (`CityParticipationCommandRecovery`; exact key set per kind; COMPLETE receipt) |
| `/api/city-game/task-history` | GET `regionId` | `K60CityHistoryFairnessContractTests.testTaskHistoryPageIsGetWithRegionOnlyAndDecodesOwnItems` | pinned (memberId, readOnly, pageSize, nextBeforeInstanceId, items instanceId/seasonId/status/attempts/title/effectsStatus) |
| `/api/city-game/task-history/instance/{instanceId}` | GET `regionId` | `K60CityHistoryFairnessContractTests.testTaskHistoryDetailIsGetOnInstancePathAndDecodesAttemptsAndResult` | pinned (instance, attempts requestId/passed, result outcome/attemptNumber) |
| `/api/city-game/fairness/report` | GET `asOf, boardId, queryId, regionId, rulesVersion, seasonId` | `K60CityHistoryFairnessContractTests.testFairnessReportIsGetWithScopeQueryAndAsOfAndDecodesCohortRatio` | pinned (`CityFairnessReader`; queryId echo, mature/denominator ratio 3/5, metricVersion, factRevision, formulaId, coverageGaps, members) |
| `/api/city-game/fairness/outing` | GET `asOf, boardId, queryId, regionId, rulesVersion, seasonId` | `K60CityHistoryFairnessContractTests.testFairnessOutingIsGetWithSameScopeQueryAndDecodesOwnOutings` | pinned (maturity, showsRatio, t0, outings inWindow/reason) |
| `/api/city-game/state/deltas` | GET `regionId, boardId, seasonId, rulesReleaseId, revision, south, west, north, east, datum, zoom, layers, limit, sync, cursor` | `K60CityHistoryFairnessContractTests.testOrderedMapDeltasIsGetWithOriginalScopeAndCursorAndDecodesReplacedPoint` | pinned (`CityOrderedMapReader`; opening `state/snapshot` without cursor, then deltas; replaced point availability/merchantVersion/ownership) |
| `/api/city-game/acquisition/state` | GET `regionId` | `K60CityHistoryFairnessContractTests.testAcquisitionStateIsGetWithRegionOnlyAndDecodesBindingAndCandidates` | pinned (`CityAcquisitionService`; memberId, writeApproved, teamId, binding rules, candidates pointCost/actionCost/termSeconds) |
| `/api/city-game/territory/property/{propertyId}` | GET (no query) | `K60CityHistoryFairnessContractTests.testTerritoryPropertyIsGetOnIDPathAndDecodesPropertyCard` | pinned (`CityMonopolyService`; tier, lvl, holder, protectedUntil, deed photo, visits, invested, yields, multipliers, district, deedSerial) |
| `/api/city-game/arrival-evidence/merchant` | GET | — | deferred-merchant |

Slice notes:
- Drives the real City senders (player rules, action budget, participation, neutral/onsite/arrival, task history, fairness, ordered map, acquisition, monopoly) through their real route-checking transports. Fixtures pass each service's own validation. No MP page (native-only CITY feature), so no Core model change.
- Game writes, request shape only; no switch changed. 4 Swift traps checked by hand; not compiled (no toolchain in the cloud).

## Slice 10 (11-29): community trust, compliance, content landing, external-game review, channel redeem, 23 paths

| path | method | test | status |
|---|---|---|---|
| `/api/community-trust/contributions/taxonomy` | GET (no query) | `K60CommunityTrustContractTests.testContributionTaxonomyIsGetWithoutQueryAndDecodesKnownIssueTypesOnly` | pinned (needs `ISSUE_REPORT`; unknown issue codes dropped; labels) |
| `/api/community-trust/contributions/submit` | POST JSON `merchantId, contributionType, issueType, description, idempotencyKey` | `K60CommunityTrustContractTests.testContributionSubmitIsPostJSONWithExactKeysAndDecodesReceipt` | pinned (receipt id + review status text) |
| `/api/community-trust/safety/taxonomy` | GET (no query) | `K60CommunityTrustContractTests.testSafetyTaxonomyIsGetWithoutQueryAndDecodesLevelTabsInOrder` | pinned (upper-cased, deduped, known levels only) |
| `/api/community-trust/safety/ratings` | POST JSON `merchantId, overallLevel, reason, idempotencyKey` | `K60CommunityTrustContractTests.testSafetyRatingIsPostJSONWithLevelReasonKeyAndDecodesReceiptText` | pinned (ratingId, overallLevel, ratingPeriod) |
| `/api/community-trust/reports/appeal` | POST JSON `reportId, reason, requestId` | `K60CommunityTrustContractTests.testReportAppealIsPostJSONWithReportReasonRequestIDAndDecodesStage` | pinned (MP report-detail; reportId echo + stage label) |
| `/api/community-trust/reports/mine` | GET (no query) | `K60CommunityTrustContractTests.testReportsMineIsGetWithoutQueryAndDecodesReportMineListFields` | pinned (`MemberReportProgressReader`; MP report-mine fields: id, target, reason, stage, createTime, estimatedResolveAt, decisionSummary, timeline) |
| `/api/community-trust/reports/taxonomy` | GET (no query) | `K60CommunityTrustContractTests.testReportsTaxonomyIsGetWithoutQueryAndDecodesPolicyAndReasonLabels` | pinned (policyVersion, reasons code/label) |
| `/api/community-trust/reports/submit` | POST JSON `targetType, targetId, reasonCode, policyVersion, description, requestId` | `K60CommunityTrustContractTests.testReportsSubmitIsPostJSONWithExactDraftKeysAndAcceptsCode200` | pinned (`CommunityMemberReportClient`) |
| `/api/compliance/consents/latest` | POST JSON `docType, scene` (+`scopeId, scopeType` for merchant scope) | `K60ComplianceContractTests.testConsentsLatestIsPostJSONWithDocTypeAndSceneAndDecodesConsent` | pinned (docVersion, eventType, occurredAt, scope) |
| `/api/compliance/consents` | POST JSON `docType, scene, eventType, requestId` | `K60ComplianceContractTests.testConsentsIsPostJSONWithSubjectEventRequestIDThenReadsLatestBack` | pinned (REVOKE; no client docVersion; latest read back) |
| `/api/compliance/usage-records` | GET `beforeId` | `K60ComplianceContractTests.testUsageRecordsIsGetWithBeforeIDAndDecodesEvidencePage` | pinned (privacy page history; accountId, readOnly, items id/docType/docVersion/eventType/requestId/occurredAt, nextBeforeId) |
| `/api/compliance/usage-records/request` | GET `requestId` | `K60ComplianceContractTests.testUsageRecordsRequestIsGetWithRequestIDAndDecodesSourceDocument` | pinned (record, latestRecordId, document availability/title/content/publishedAt) |
| `/api/content-landing/info` | POST JSON `topicId` | `K60ContentLandingContractTests.testInfoIsPostJSONWithTopicIDOnlyAndDecodesLandingFact` | pinned (version, summary, group/school tri-state, group/age counts, accessibility, canonicalPath, translation fields) |
| `/api/content-landing/save` | POST JSON `topicId, expectedVersion, landingSummary, groupEligible, schoolEligible, groupMinPeople, groupMaxPeople, ageMin, ageMax, accessibilityNote` (empty counts omitted) | `K60ContentLandingContractTests.testSaveIsPostJSONWithVersionedLandingKeysAndNoMoneyKeys` | pinned (no price/status key) |
| `/api/content-landing/translation/save` | POST JSON `topicId, locale, title, subtitle, summary` | `K60ContentLandingContractTests.testTranslationSaveIsPostJSONWithLocaleTitleSubtitleSummaryOnly` | pinned (never sends translationState) |
| `/api/external-game/signing-key` | GET (no query) | `K60ExternalGameReviewContractTests.testSigningKeyIsGetWithoutQueryAndDecodesKeyAlgorithmAndRawKey` | pinned |
| `/api/external-game/submissions/mine` | GET `limit` | `K60ExternalGameReviewContractTests.testSubmissionsMineIsGetWithLimitAndDecodesStatusAndActions` | pinned (status, rejectReason, canCancel, canResubmit, reviewDueAt) |
| `/api/external-game/submissions` | POST multipart `requestId, monetization=NONE, archive` | `K60ExternalGameReviewContractTests.testSubmissionsIsPostMultipartWithRequestIDMonetizationArchiveAndDecodesSubmission` | pinned |
| `/api/external-game/submissions/{id}/cancel` | POST JSON `requestId` | `K60ExternalGameReviewContractTests.testSubmissionCancelIsPostJSONWithRequestIDOnlyAndDecodesCancelled` | pinned |
| `/api/external-game/submissions/{id}/resubmit` | POST multipart `requestId, monetization=NONE, archive` | `K60ExternalGameReviewContractTests.testSubmissionResubmitIsPostMultipartOnIDPathAndDecodesPending` | pinned |
| `/api/external-game/reports` | POST JSON `requestId, gameId, reasonCode, blocked, version, sha256, detail` | `K60ExternalGameReviewContractTests.testReportsIsPostJSONWithGameReasonBlockedVersionShaDetailAndDecodesReportID` | pinned (reportId, knownToCatalog) |
| `/api/channel/redeem/status` | GET (no query; guest without Authorization) | `K60ChannelRedeemContractTests.testRedeemStatusIsGetWithoutQueryForGuestAndDecodesExactTrueOnly` | pinned (`platformCodeEnabled` exactly true; numeric 1 is false) |
| `/api/channel/redeem` | POST JSON `code, requestId` | `K60ChannelRedeemContractTests.testRedeemIsPostJSONWithCodeAndRequestIDOnlyAndDecodesSeatReceipt` | pinned (event seats, not a payment; productName, seatCount, validFrom/To, registrationNo, replayed) |

Slice notes:
- Real senders driven through recording transports; fixtures pass each service's own validation. The decoders already carry every field the MP report-mine/report-detail pages show, so no Core model change.
- Writes are request shape only; no switch changed. 4 Swift traps checked by hand (no `await` in assert autoclosures, no `hash/description/name` properties, `OperationEndpointApproval` built with `try`, no `[Any]` equality); not compiled (no toolchain in the cloud).

## Slice 11 (11-29): audit + guard appeal, club edition empty reason, AI NPC / theme draft V2 / author-write receipt, AI publishing helpers, NPC chat data — 21 paths

| path | method | test | status |
|---|---|---|---|
| `/api/audit/timeline` | GET `bizType, bizId` | `K60AuditAppealContractTests.testAuditTimelineIsGetWithBizTypeAndBizIDAndDecodesRoundsProblemsAndAppeal` | pinned |
| `/api/audit/appeal` | POST `requestId, bizType, bizId, reason, attachments` | `K60AuditAppealContractTests.testAuditAppealIsPostJSONWithFrozenCommandAndDedupedAttachments` | pinned |
| `/api/audit/appeal/receipt` | GET `bizType, bizId, requestId` | `K60AuditAppealContractTests.testAuditAppealReceiptIsGetWithBizTypeBizIDRequestIDAndConfirmsOnlyTheSameIntent` | pinned |
| `/api/audit/guard/reference` | GET `guardLogId, arrivalRequestId` | `K60AuditAppealContractTests.testGuardReferenceIsGetWithGuardLogIDAndArrivalRequestIDAndDecodesEligibility` | pinned (via `PlayGuardAppealFlow`) |
| `/api/audit/guard/appeal` | POST `guardLogId, arrivalRequestId, requestId, reason, evidence(null), attachments([])` | `K60AuditAppealContractTests.testGuardAppealIsPostJSONWithNullEvidenceThenReceiptIsGetWithGuardLogIDAndRequestID` | pinned (via `PlayGuardAppealFlow`) |
| `/api/audit/guard/appeal/receipt` | GET `guardLogId, requestId` | `K60AuditAppealContractTests.testGuardAppealIsPostJSONWithNullEvidenceThenReceiptIsGetWithGuardLogIDAndRequestID` | pinned |
| `/api/club-compensation/editions/empty-reason` | POST `clubId` | `K60AuditAppealContractTests.testEditionEmptyReasonIsPostJSONWithClubIDAndDecodesReasonCode` | pinned (read; other-club answer dropped) |
| `/api/ai/npc/profile` | GET `scope=global` / `scope=node, nodeId` | `K60AINPCThemeDraftContractTests.testNPCProfileGlobalIsGetWithScopeGlobalAndDecodesFirstProfileID + testNPCProfileNodeIsGetWithScopeNodeAndNodeIDAndBuildsStoryCharacters` | pinned |
| `/api/ai/npc/event` | GET `profileId, eventType, cacheOnly=true` | `K60AINPCThemeDraftContractTests.testNPCEventIsGetWithProfileEventTypeAndCacheOnlyAndDecodesLine` | pinned |
| `/api/ai/npc/chat` | POST `requestId, bizId, message` | `K60AINPCThemeDraftContractTests.testNPCChatIsPostJSONWithRequestIDBizIDTrimmedMessageAndDecodesReply` | pinned |
| `/api/ai/npc/chat/request` | GET `requestId, scope, bizId` | `K60AINPCThemeDraftContractTests.testNPCChatRequestIsGetWithRequestIDScopeBizIDAndNeverResends` | pinned |
| `/api/ai/theme/draft/prepare` | POST `prepareKey, idea, productType` | `K60AINPCThemeDraftContractTests.testThemeDraftPrepareIsPostJSONWithPrepareKeyIdeaProductTypeAndDecodesView` | pinned |
| `/api/ai/theme/draft/execute` | POST `requestId` | `K60AINPCThemeDraftContractTests.testThemeDraftExecuteIsPostJSONWithOnlyRequestIDAndDecodesSucceededResult` | pinned |
| `/api/ai/theme/draft/request` | GET `requestId` or `prepareKey` | `K60AINPCThemeDraftContractTests.testThemeDraftRequestIsGetByRequestIDOrByPrepareKeyAndDecodesView` | pinned |
| `/api/ai/theme/draft/recovery` | GET (none) / `beforeId` | `K60AINPCThemeDraftContractTests.testThemeDraftRecoveryIsGetWithOptionalBeforeIDAndDecodesItems` | pinned |
| `/api/author-write/receipt` | GET `operation, requestId` | `K60AINPCThemeDraftContractTests.testAuthorWriteReceiptIsGetWithOperationAndRequestIDAndDecidesFoundOrReplay` | pinned |
| `/api/ai/safety/precheck` | POST `title, subtitle, description, nodes` | `K60AIPublishingAssistContractTests.testSafetyPrecheckIsPostJSONWithTheFourDTOKeysAndClassifiesIssues (+ quota skip)` | pinned |
| `/api/ai/template/fill` | POST `shopName, extraNote, category, reward, playStyle` | `K60AIPublishingAssistContractTests.testTemplateFillIsPostJSONWithShopNameExtraNoteCategoryRewardPlayStyleAndDecodesSuggestion` | pinned |
| `/api/ai/club/design` | POST `idea, clubStyle, targetDurationMin` | `K60AIPublishingAssistContractTests.testClubDesignIsPostJSONWithIdeaClubStyleDurationAndDecodesPlan` | pinned |
| `/api/ai/npc/chat/data/export` | GET (no query, no body, `Cache-Control: no-store`) | `K60AIPublishingAssistContractTests.testNPCChatDataExportIsGetWithoutBodyOrQueryAndDecodesRecordsAndRetention` | pinned |
| `/api/ai/npc/chat/data/delete` | POST `{}` | `K60AIPublishingAssistContractTests.testNPCChatDataDeleteIsPostWithEmptyJSONBodyAndDecodesDeletedCount` | pinned (behind its own endpoint approval) |

Slice notes:
- Services driven: `PlayerGapService` (+ `PlayGuardAppealFlow`, `CreatorAuditTimeline`, `CreatorAuditAppealCommand.confirmedAppealID`), `G6CapabilitySource` (+ `G6RoamNPCCoordinator`, `G6StoryCharacters`, `G6NPCChat.reply`, `G6AIThemeDraftView`, `G6AIThemeDraftRecoveryPage`, `G6AuthorWrite.decide`), `PublishingAuxiliaryService` via `AISafetyPrecheckRunner`, `AITemplateFillRunner`, `ClubAIDesignGenerator` (+ `ClubAIDesignResult`), `AccountComplianceService.readNPCChatData`, `NPCChatLogDeletionService`.
- No decoder dropped a field the MP shows, so no Core model changed. No money route in this slice; `club-compensation/editions/empty-reason` is a read.
- 4 Swift traps checked by hand (no `await` inside assert/unwrap autoclosures, no `hash/description/name` properties, every `OperationEndpointApproval` built with `try` in a throwing test, `[Any]` compared by `.count`). Not compiled (no toolchain in the cloud).

## Slice 12 (11-29): cooperation reads, club settlement summary, versioned content drafts, FE reference settlement — 26 paths

| path | method | test | status |
|---|---|---|---|
| `/api/coop/list` | POST `{}` | `K60CoopFlowReadContractTests.testCoopListIsPostWithEmptyBodyAndDecodesSentAndReceivedInvites (+ missing `sent` → malformed)` | pinned |
| `/api/coop/pool/list` | POST `{}` | `K60CoopFlowReadContractTests.testPoolListIsPostWithEmptyBodyAndDecodesRows` | pinned |
| `/api/coop/pool/mine` | POST `{}` | `K60CoopFlowReadContractTests.testPoolMineIsPostWithEmptyBodyAndDecodesApplicationArray` | pinned |
| `/api/coop/pool/received` | POST `{}` | `K60CoopFlowReadContractTests.testPoolReceivedIsPostWithEmptyBodyAndDecodesApplicationArray` | pinned |
| `/api/coop/candidates/received` | POST `{}` | `K60CoopFlowReadContractTests.testCandidatesReceivedIsPostWithEmptyBodyAndDecodesRegistrationRows` | pinned |
| `/api/coop/finance` | POST `{}` | `K60CoopFlowReadContractTests.testFinanceIsPostWithEmptyBodyAndSettlementDecodesIncomeAndArrival` | pinned (read; via `settlement(source: .finance)`) |
| `/api/coop/mybiz` | POST `{}` | `K60CoopFlowReadContractTests.testMyBizIsPostWithEmptyBodyAndSettlementDecodesAmountPayeeAndStatus` | pinned (read; via `settlement(source: .mybiz)`) |
| `/api/club/settlement/summary` | POST `clubId` (+ `personal: true`) | `K60CoopFlowReadContractTests.testClubSettlementSummaryIsPostWithClubIDAndOptionalPersonalFlag` | pinned (read only) |
| `/api/coop/perk-template/list` | POST `{}` | `K60CoopFlowReadContractTests.testPerkTemplateListIsPostWithEmptyBodyAndDecodesTemplateArray` | pinned |
| `/api/coop/perks/list` | POST `inviteId` | `K60CoopFlowReadContractTests.testPerksListIsPostWithInviteIDAndDecodesPerkArray` | pinned |
| `/api/coop/review/summary` | POST `toId` | `K60CoopFlowReadContractTests.testReviewSummaryIsPostWithToIDAndDecodesScore` | pinned |
| `/api/coop/credit` | POST `memberId` / `{}` | `K60CoopFlowReadContractTests.testCreditIsPostWithOptionalMemberIDAndDecodesLevel` | pinned |
| `/api/coop/complaint/topics` | POST `{}` | `K60CoopFlowReadContractTests.testComplaintTopicsIsPostWithEmptyBodyAndDecodesTopicArray` | pinned |
| `/api/coop/complaint/mine` | POST `{}` | `K60CoopFlowReadContractTests.testComplaintMineIsPostWithEmptyBodyAndDecodesProgressArray` | pinned |
| `/api/coop/deposit/status` | POST `inviteId` | `K60CoopFlowReadContractTests.testDepositStatusIsPostWithInviteIDAndDecodesDueAndState` | pinned (read; no deposit payment sent) |
| `/api/coop/invite/request` | GET `requestId` | `K60CoopFlowReadContractTests.testInviteRequestIsGetWithRequestIDQueryAndNoBody` | pinned |
| `/api/coop/invite/requests` | GET `limit`, `before` | `K60CoopFlowReadContractTests.testInviteRequestsIsGetWithLimitAndOptionalBeforeCursor` | pinned |
| `/api/coop/supply-stations` | GET `topicId, merchantMemberId` | `K60CoopFlowReadContractTests.testSupplyStationsIsGetWithTopicIDAndMerchantMemberID` | pinned |
| `/api/content-draft/list` | POST form `business_type, scope` | `K60ContentDraftContractTests.testListIsPostFormWithScopeAndBusinessTypeAndDecodesDraftRowWithUpdateTime` | pinned |
| `/api/content-draft/restore` | POST form `draft_id, scope` | `K60ContentDraftContractTests.testRestoreIsPostFormWithDraftIDAndScopeAndDecodesRecord` | pinned |
| `/api/content-draft/save` | POST JSON `businessType, clientDraftKey, payloadJson, expectedVersion, deviceId, scope` | `K60ContentDraftContractTests.testSaveThenDeleteArePostJSONWithExactKeysThroughTheCoordinator` | pinned (via `ContentDraftCoordinator`) |
| `/api/content-draft/delete` | POST JSON `id, expectedVersion, scope` | `K60ContentDraftContractTests.testSaveThenDeleteArePostJSONWithExactKeysThroughTheCoordinator` | pinned (via `ContentDraftCoordinator`) |
| `/api/content-draft/publish` | (none) | `K60ContentDraftContractTests.testPublishIsCatalogedButHasNoCoreRoute` | pinned (catalog only; `ContentDraftRoute` has no publish case, nothing is sent) |
| `/api/fe/reference-settlement/payer` | GET `from, to` (trimmed, omitted when empty) | `K60FEReferenceSettlementContractTests.testPayerListIsGetWithTrimmedFromToAndDecodesItems + testPayerListWithoutDatesSendsNoQuery` | pinned |
| `/api/fe/reference-settlement/settle` | POST JSON `ids, voucherNo` | `K60FEReferenceSettlementContractTests.testSettleIsPostJSONWithPositiveIDsAndTrimmedVoucherOnlyWhenPayoutIsOpen` | pinned (money write: request shape only; nothing sent with the payout switch closed or `allowsMoneyWrite: false`) |
| `/api/fe/reference-settlement/dispute` | POST JSON `id, note` | `K60FEReferenceSettlementContractTests.testDisputeIsPostJSONWithIDAndTrimmedNoteOnlyWhenPayoutIsOpen` | pinned (money write: request shape only; nothing sent with the payout switch closed) |

Slice notes:
- Services driven: `CoopFlowService.read` / `.settlement` (MP `pages/coop/list`, `pages/coop/settlement-detail`), `ContentDraftService` + `ContentDraftCoordinator` (journal fake mirrors `VersionedContentDraftTests`), `ClubFEReferenceSettlementClient` (MP `pages/club/settlement/index`).
- Coop reads decode into the lossless `CoopFlowJSON`, so no field the MP list shows can be dropped. `FEReferenceSettlementItem` keeps every field the component renders. No Core model changed.
- Money writes (`settle`, `dispute`): the payout derivation is opened only inside the test (`ReleaseMoneyWriteSwitch.testDerivation`, restored in `defer`); the shipped switch is unchanged. Deposit status is a read.
- The 4 Swift traps and the 12:40 rules checked by hand: no `await` inside assert/unwrap autoclosures, no `hash/description/name` properties, `try APIConfiguration(...)` in throwing helpers, every `throws` helper called with `try`, no `[Any]` equality (bodies compared as `Set(keys)` and typed casts). Every Core symbol was grepped for its signature. Not compiled (no toolchain in the cloud).

## Slice 13 (11-29): approved-topic review and release, circle theme, analytics batch, city nodes, my-project activity writes — 20 paths

| path | method | test | status |
|---|---|---|---|
| `/api/approved-topic-release/v1/review/sources` | POST JSON `topicId, observedAuditTaskId` | `K60ApprovedTopicReleaseContractTests.testReviewSourcesIsPostWithTopicAndObservedTaskAndDecodesConfirmationGroups` | pinned |
| `/api/approved-topic-release/v1/review/prepare` | POST JSON `topicId, observedAuditTaskId` (`sourceSelections` only when chosen) | `K60ApprovedTopicReleaseContractTests.testReviewPrepareIsPostWithTopicAndObservedTaskOnlyAndDecodesCapture` | pinned |
| `/api/approved-topic-release/v1/review/submit` | POST JSON `topicId, observedAuditTaskId, observedAuditTaskVersion, sourceConfigVersion, snapshotHash, requestId` | `K60ApprovedTopicReleaseContractTests.testReviewSubmitIsPostWithTheSixSelectorKeysAndDecodesReceipt` | pinned |
| `/api/approved-topic-release/v1/review/status` | POST JSON (same six read-selector keys) | `K60ApprovedTopicReleaseContractTests.testReviewStatusIsPostWithReadSelectorAndDecodesTheSameReceipt` | pinned |
| `/api/approved-topic-release/v1/review/current` | POST JSON (same six read-selector keys) | `K60ApprovedTopicReleaseContractTests.testReviewCurrentIsPostWithReadSelectorAndDecodesObservation` | pinned |
| `/api/approved-topic-release/v1/prepare` | POST JSON `topicId, auditTaskId` | `K60ApprovedTopicReleaseContractTests.testReleasePrepareIsPostWithTopicAndAuditTaskAndDecodesApprovedSummary` | pinned |
| `/api/approved-topic-release/v1/publish` | POST JSON `topicId, auditTaskId, auditTaskVersion, auditSnapshotHash, expectedHeadRevision, expectedManifestHash, requestId` | `K60ApprovedTopicReleaseContractTests.testReleasePublishAndStatusArePostWithTheSevenCommandKeysAndDecodeReceipt` | pinned |
| `/api/approved-topic-release/v1/status` | POST JSON (same seven command keys) | `K60ApprovedTopicReleaseContractTests.testReleasePublishAndStatusArePostWithTheSevenCommandKeysAndDecodeReceipt` | pinned |
| `/api/circle-theme/session` | POST JSON `topicId` | `K60CircleThemeCityNodeContractTests.testCircleSessionOpenIsPostJSONWithTopicIDAndReturnsSessionID` | pinned |
| `/api/circle-theme/session/join` | POST JSON `inviteCode` (trimmed, uppercased) | `K60CircleThemeCityNodeContractTests.testCircleSessionJoinIsPostJSONWithTrimmedUppercasedInviteCode` | pinned |
| `/api/circle-theme/session/record` | POST JSON `sessionId, offerId, note` | `K60CircleThemeCityNodeContractTests.testCircleSessionRecordIsPostJSONWithSessionOfferAndTrimmedNote (+ card readback `testCircleCardDecodesTheRecordsAndAnswersTheWritesAreConfirmedBy`)` | pinned |
| `/api/circle-theme/session/answer` | POST JSON `sessionId, stage, value` | `K60CircleThemeCityNodeContractTests.testCircleSessionAnswerIsPostJSONWithSessionStageAndTrimmedValue` | pinned |
| `/api/circle-theme/instance/configure` | POST JSON `topicId, candidateCodes, scope` | `K60CircleThemeCityNodeContractTests.testCircleInstanceConfigureIsPostJSONWithTopicCandidateCodesAndEmptyScope (+ empty list sends nothing)` | pinned |
| `/api/analytics/events/batch` | POST JSON `events[]` (12 keys per event) | `K60CircleThemeCityNodeContractTests.testAnalyticsBatchIsPostJSONWithEventsArrayOfTwelveKeysAndCountsAccepted (+ partial `accepted` is not confirmed)` | pinned |
| `/api/city/nodes` | GET `lat, lng, radius, keyword` (+ `categoryId, tag, cityRole` when set) | `K60CircleThemeCityNodeContractTests.testCityNodesIsGetWithCenterRadiusKeywordAndDecodesMapRows` | pinned |
| `/api/city/nodes/favorites` | GET (no query) | `K60CircleThemeCityNodeContractTests.testCityNodeFavoritesIsGetWithoutQueryAndDecodesMyLikeRows` | pinned |
| `/api/city/nodes/favorite` | POST JSON `{}` on `api/city/nodes/{id}/favorite` | `K60CircleThemeCityNodeContractTests.testCityNodeFavoriteToggleIsPostJSONEmptyBodyOnTheNodeAndReadsFavorited` | pinned (catalog literal; the sender is the templated `{id}/favorite` route) |
| `/api/activity/update_publish_status` | POST multipart `id, scope` | `K60ActivityMyProjectContractTests.testUpdatePublishStatusIsPostFormWithIDAndScopeAndDoneOn200` | pinned |
| `/api/activity/delete` | POST multipart `id, scope` | `K60ActivityMyProjectContractTests.testActivityDeleteIsPostFormWithIDAndScopeAndSurfacesServerMessage` | pinned |
| `/api/activity/publish_precheck` | POST form-urlencoded `scope=MERCHANT` (merchant hosts) / empty | `K60ActivityMyProjectContractTests.testPublishPrecheckIsPostFormWithMerchantScopeOnlyForMerchantHosts (+ body 403 → denied, transport 403 → failed)` | pinned |

Slice notes:
- Services driven: `ApprovedTopicReviewClient` (+ `ApprovedTopicReviewJournal` for the submit/status/current records), `ApprovedTopicReleasePreparationClient`, `ApprovedTopicReleasePublicationClient` (+ `ApprovedTopicReleasePublicationJournal`), `PlayExperienceService.circleOpen/circleWrite` and `PlayCircleCard` (MP `pages/play/circle/index`), `PlayerGapService.configureCircleInstance/postAnalyticsBatch/favoriteCityNodes/toggleCityNodeFavorite/publishPrecheck`, `SearchMapService.cityNodes`, `MyProjectHTTPMutator` + `MyProjectMutationBuilder` (MP `subpackageA/pages/myproject/index`).
- Approved-topic fixtures reuse the Core synthetic server shapes (`ApprovedTopicReviewSynthetic`, `ApprovedTopicReleaseSyntheticSource.preparationData`) so the strict decoders see the real key sets. No decoder dropped a field the MP shows (`mylike` rows keep `poiId, name, address, cover/coverImg`; city-node rows keep every map field), so no Core model changed.
- No money route in this slice. `api/activity/cancel` (refunds) is not sent; its switch is unchanged.
- The 4 Swift traps and the 12:40 rules checked by hand: no `await` inside assert/unwrap autoclosures (every async result is bound to a `let` first), no `hash/description/name` properties, `try APIConfiguration(...)` and `try OperationEndpointApproval(...)` inside throwing helpers called with `try`, no `[Any]` equality (bodies compared as `Set(keys)`, typed casts or `[String: ProjectEditJSON]`). Every Core symbol was grepped for its signature. Not compiled (no toolchain in the cloud).

## Slice 14 (11-29): club posts (MP `pages/club/detail/index` posts tab) — 17 paths

| path | method | test | status |
|---|---|---|---|
| `/api/club/post/list` | POST JSON `clubId, limit` (+ `beforeId` on a later page) | `K60ClubPostContractTests.testPostListIsPostJSONWithClubIDAndLimitAndDecodesCardAndRepostFields` (+ `testPostListSendsBeforeIDOnlyForALaterPage`) | pinned |
| `/api/club/post/feed` | POST JSON `scope=all, limit, beforeId` | `K60ClubPostContractTests.testPostFeedIsPostJSONWithScopeAllLimitBeforeIDAndDecodesClubCountAndHasMore` | pinned |
| `/api/club/post/comment/list` | POST JSON `postId` | `K60ClubPostContractTests.testCommentListIsPostJSONWithPostIDAndDecodesAuthorRows` | pinned |
| `/api/club/post/history` | POST JSON `id` | `K60ClubPostContractTests.testPostHistoryIsPostJSONWithIDAndDecodesRevisionSnapshots` | pinned |
| `/api/club/post/like-state` | POST JSON `id, clubId` | `K60ClubPostContractTests.testLikeStateIsPostJSONWithIDAndClubIDAndDecodesLikedAndCount` | pinned |
| `/api/club/post/create` | POST JSON `clubId, content, images, refType, refId` (`type=2` for notices) | `K60ClubPostContractTests.testPostCreateIsPostJSONWithClubContentImagesAndPlayRecordRef` (+ `testPostCreateNoticeAddsTypeTwoForAdministrators`) | pinned |
| `/api/club/post/update` | POST JSON `id, content, images, version, requestId` | `K60ClubPostContractTests.testPostUpdateIsPostJSONWithIDContentImagesVersionAndRequestID` | pinned |
| `/api/club/post/pin` | POST JSON `id, pinned, version, requestId` | `K60ClubPostContractTests.testPostPinIsPostJSONWithIDPinnedVersionAndRequestIDForNotices` | pinned |
| `/api/club/post/delete` | POST JSON `id` | `K60ClubPostContractTests.testPostDeleteIsPostJSONWithIDOnly` | pinned |
| `/api/club/post/report` | POST JSON `id` | `K60ClubPostContractTests.testPostReportIsPostJSONWithIDOnlyForSomeoneElsesPost` | pinned |
| `/api/club/post/like` | POST JSON `postId, liked` (target, not a toggle) | `K60ClubPostContractTests.testPostLikeIsPostJSONWithPostIDAndIdempotentLikedTarget` (+ code 403 → `.rejected(403)`) | pinned |
| `/api/club/post/repost` | POST JSON `postId` | `K60ClubPostContractTests.testPostRepostIsPostJSONWithPostIDOnly` | pinned |
| `/api/club/post/repost/undo` | POST JSON `postId` | `K60ClubPostContractTests.testPostRepostUndoIsPostJSONWithPostIDOnly` | pinned |
| `/api/club/post/comment/create` | POST JSON `postId, content` | `K60ClubPostContractTests.testCommentCreateIsPostJSONWithPostIDAndContent` | pinned |
| `/api/club/post/comment/delete` | POST JSON `id` | `K60ClubPostContractTests.testCommentDeleteIsPostJSONWithCommentIDOnly` | pinned |
| `/api/club/post/comment/report` | POST JSON `id` | `K60ClubPostContractTests.testCommentReportIsPostJSONWithCommentIDOnlyForSomeoneElsesComment` | pinned |
| `/api/club/post/operation/receipt` | POST JSON `clubId, postId, commentId, operationId, operationKind, requestId, version` | `K60ClubPostContractTests.testOperationReceiptIsPostJSONWithTheSevenSelectorKeysAndDecodesStatus` | pinned |

Slice notes:
- Services driven: `ClubCommunityService` (`read` for list/feed/comments/history; `submit` with the test-only `.reviewedInjection` grant for every post and comment write), `PlayerGapService.clubPostLikeState`, `ClubCommunityHTTPPendingOutcomeQuery` (enabled dormant adapter).
- Fixtures follow the MP posts tab (pinned 公告 type 2, play-record ref with `sportName`/`sportTopicId`, repost rows with `reposterNick`, `viewerReposted`/`repostCount`, `isFollowTheUser`). Every field the MP card reads is decoded by `ClubCommunityPost`/`ClubCommunityFeedItem`, so no Core model changed. The MP branch `item.refUnavailable` has no server field in any spec or Core file (it is computed on the MP side), so nothing was added for it.
- No money route in this slice. Write requests are only built against the recording transport; release grants are unchanged.
- 4 Swift traps + 12:40 rules checked by hand: no `await` inside assert/unwrap autoclosures, no `hash/description/name` properties, no `[Any]` equality (bodies compared as `Set(keys)` and typed casts), every Core symbol grepped (`submit` is internal → `@testable`; `ClubCommunityPendingTarget`/`ClubCommunityPendingRecord` inits throw and are called with `try`). JSON literals contain no `"#`. Not compiled (no toolchain in the cloud).

## Slice 15 (11-29): club governance, roles, join requests (MP `pages/club/governance`, `pages/club/roles`, `pages/club/join-requests`, club detail leaderboard) — 20 paths

| path | method | test | status |
|---|---|---|---|
| `/api/club/access/me` | POST JSON `clubId` (+ `activityId` for event scope) | `K60ClubGovernanceContractTests.testAccessMeIsPostJSONWithClubIDAndDecodesRolesPermissionsAndRoleManagement (+ testAccessMeAddsActivityIDForAnEventScopedRead)` | pinned |
| `/api/club/governance/list` | POST JSON `clubId` (after access/me) | `K60ClubGovernanceContractTests.testGovernanceListIsPostJSONWithClubIDAndKeepsEveryBanRowFieldTheMPShows` | pinned |
| `/api/club/governance/cases/mine` | POST JSON `clubId`; envelope sibling `activeBan` kept | `K60ClubGovernanceContractTests.testCasesMineIsPostJSONWithClubIDAndCarriesActiveBanBesideTheCaseRows` | pinned |
| `/api/club/roles/list` | POST JSON `clubId` | `K60ClubGovernanceContractTests.testRolesListIsPostJSONWithClubIDAndKeepsOnlyDelegableClubRolesAndAssignments` | pinned |
| `/api/club/recruit/overview` | POST JSON `clubId, topicId` | `K60ClubGovernanceContractTests.testRecruitOverviewIsPostJSONWithClubAndTopicIDsAndDecodesNodes` | pinned |
| `/api/club/dissolution-blockers` | POST JSON `id` | `K60ClubGovernanceContractTests.testDissolutionBlockersIsPostJSONWithIDAndDecodesDepositsAndSettlements` | pinned |
| `/api/club/leaderboard` | POST JSON `id, sortBy` (composite/mileage/pace/duration) | `K60ClubGovernanceContractTests.testLeaderboardIsPostJSONWithIDAndSortByAndDecodesRankingFields` | pinned |
| `/api/club/governance/ban` | POST JSON `clubId, targetMemberId, reason, requestId, durationDays` (7/30/90) | `K60ClubGovernanceContractTests.testBanIsPostJSONWithClubTargetReasonRequestIDAndChosenDayCount` | pinned |
| `/api/club/governance/unban` | POST JSON `clubId, banId, version, reason, requestId` | `K60ClubGovernanceContractTests.testUnbanIsPostJSONWithClubBanIDVersionReasonAndRequestID` | pinned |
| `/api/club/governance/owner/transfer` | POST JSON `clubId, targetMemberId, reason, requestId` | `K60ClubGovernanceContractTests.testOwnerTransferIsPostJSONWithClubTargetReasonAndRequestID` | pinned |
| `/api/club/governance/cases/report` | POST JSON `clubId, targetType, targetId, reason, requestId, evidence={}` | `K60ClubGovernanceContractTests.testCaseReportIsPostJSONWithTargetTypeIDReasonRequestIDAndEmptyEvidence` | pinned |
| `/api/club/governance/cases/appeal` | POST JSON `clubId, reason, requestId` | `K60ClubGovernanceContractTests.testCaseAppealIsPostJSONWithClubReasonAndRequestIDOnly` | pinned |
| `/api/club/roles/assign` | POST JSON `clubId, targetMemberId, roleCode, requestId` (+ `activityId, customerPhoneVisible` for EVENT_CHECKIN) | `K60ClubGovernanceContractTests.testRoleAssignIsPostJSONWithClubTargetRoleCodeAndRequestID (+ testRoleAssignForAnEventCheckInDelegateAddsActivityIDAndPhoneVisibility)` | pinned |
| `/api/club/roles/revoke` | POST JSON `clubId, assignmentId, version, reason, requestId` | `K60ClubGovernanceContractTests.testRoleRevokeIsPostJSONWithClubAssignmentVersionReasonAndRequestID` | pinned |
| `/api/club/dissolve` | POST JSON `id, dissolveConfirmed, memberConsequencesConfirmed` (request shape only) | `K60ClubGovernanceContractTests.testDissolveIsPostJSONWithIDAndBothConfirmationsOnly` | pinned |
| `/api/club/become-leader` | POST JSON the 14 host-application fields, no `clubId` | `K60ClubGovernanceContractTests.testBecomeLeaderIsPostJSONWithTheFourteenHostApplicationFields` | pinned |
| `/api/club/join-requests` | POST JSON `clubId` (after `api/club/detail`) | `K60ClubGovernanceContractTests.testJoinRequestsIsPostJSONWithClubIDAndDecodesApplicantRows` | pinned |
| `/api/club/join-request/approve` | POST JSON `clubId, memberId` | `K60ClubGovernanceContractTests.testJoinRequestApproveIsPostJSONWithClubAndMemberIDs` | pinned |
| `/api/club/join-request/reject` | POST JSON `clubId, memberId` (+ optional `reviewReason`) | `K60ClubGovernanceContractTests.testJoinRequestRejectIsPostJSONWithClubMemberAndOptionalReviewReason` | pinned |
| `/api/club/remove-member` | POST JSON `clubId, memberId`; a reason is refused before send | `K60ClubGovernanceContractTests.testRemoveMemberIsPostJSONWithClubAndMemberIDsAndNeverCarriesAReason` | pinned |

Slice notes:
- Services driven: `ClubGovernanceService.read` (access/me preflight first, as the app does) and `ClubGovernanceService.dispatch` through a `ClubGovernanceOfflineTransport` recorder; `ClubManagementService.snapshot/perform` (join requests, approve/reject, remove-member).
- Fixtures follow the MP list fields (governance: `targetNickname`, `bannedAt`, `expiresAt`, `unbanReason`, `canClubUnban`, `decisionReason`, `createTime`, `activeBan.banReason`; roles: `memberName`, `roleName`, `summary`; join-requests: `joinTime` → `requestTimeText`, `joinMessage`). `ClubGovernanceValue` is lossless (only contact/auth keys are stripped), so every MP field survives; `ClubManagementRequest` already decodes all MP fields. No Core model changed.
- `api/club/dissolve` is a financial-risk write: request shape only, no grant or switch changed.
- 4 Swift traps + 12:40 rules checked by hand: no `await` inside assert/unwrap autoclosures, no `hash/description/name` properties, `try APIConfiguration(...)` in throwing helpers, `ClubGovernanceSession`/`ClubGovernanceCommand` inits throw and are called with `try`, bodies compared as `[String: ClubGovernanceValue]` (no `[Any]` equality); `dispatch`, `snapshot`, `perform(…token:)` are internal → `@testable`. JSON literals contain no `"#`. Not compiled (no toolchain in the cloud).

## Slice 16 (11-29): club operations console: CRM, event ops, notifications, topic settings (MP `pages/club/customers`, `customer-detail`, `event-ops`, `notify`, `topic-detail`), 28 paths

| path | method | test | status |
|---|---|---|---|
| `/api/club/crm/customers/count` | POST JSON `clubId` | `K60ClubOpsConsoleContractTests.testCRMCustomerCountIsPostJSONWithClubIDAndDecodesTotal` | pinned |
| `/api/club/crm/customers/list` | POST JSON `clubId, filter, keyword, pageNum, pageSize=50` | `K60ClubOpsConsoleContractTests.testCRMCustomerListIsPostJSONWithFilterKeywordAndPagingAndKeepsEveryRowFieldTheMPShows` | pinned (raw `phone` stripped, `phoneText` kept) |
| `/api/club/crm/customers/detail` | POST JSON `clubId, memberId` | `K60ClubOpsConsoleContractTests.testCRMCustomerDetailIsPostJSONWithClubAndMemberIDsAndDecodesSummaryRecordsTagsAndRemark` | pinned |
| `/api/club/crm/checkin/detail` | POST JSON `clubId, registrationId` | `K60ClubOpsConsoleContractTests.testCRMCheckinDetailIsPostJSONWithClubAndRegistrationIDsAndDecodesRailAndStatus` | pinned |
| `/api/club/crm/customers/tag-remark` | POST JSON `clubId, memberId, tags, remark, requestId` | `K60ClubOpsConsoleContractTests.testCRMTagRemarkIsPostJSONWithClubMemberTagsRemarkAndRequestID` | pinned |
| `/api/club/event-ops/topics` | POST JSON `clubId` | `K60ClubOpsConsoleContractTests.testEventOpsTopicsIsPostJSONWithClubIDAndDecodesTopicRows` | pinned |
| `/api/club/event-ops/series/list` | POST JSON `clubId` | `K60ClubOpsConsoleContractTests.testEventOpsSeriesListIsPostJSONWithClubIDAndDecodesSeriesRows` | pinned |
| `/api/club/event-ops/series/detail` | POST JSON `clubId, seriesId` | `K60ClubOpsConsoleContractTests.testEventOpsSeriesDetailIsPostJSONWithClubAndSeriesIDsAndDecodesVersionAndSchedule` | pinned |
| `/api/club/event-ops/series/occurrences` | POST JSON `clubId, seriesId` | `K60ClubOpsConsoleContractTests.testEventOpsSeriesOccurrencesIsPostJSONWithClubAndSeriesIDsAndKeepsUnknownCountsAsNull` | pinned |
| `/api/club/event-ops/occurrence/status` | POST JSON `clubId, activityId` | `K60ClubOpsConsoleContractTests.testEventOpsOccurrenceStatusIsPostJSONWithClubAndActivityIDsAndDecodesCancellationFacts` | pinned |
| `/api/club/event-ops/roster` | POST JSON `clubId, activityId` | `K60ClubOpsConsoleContractTests.testEventOpsRosterIsPostJSONWithClubAndActivityIDsAndKeepsTheFourBucketsAndCorrectionVersions` | pinned (roster keeps `phone`, strips `phoneText`) |
| `/api/club/event-ops/series/create` | POST JSON `clubId, topicId, recurrenceType, startDate, startTime, occurrenceCount, customDates, capacity, defaultLeadMemberId, waitlistEnabled, offerMinutes, requestId` | `K60ClubOpsConsoleContractTests.testEventOpsSeriesCreateIsPostJSONWithClubTopicScheduleAndRequestID` | pinned |
| `/api/club/event-ops/series/update-future` | POST JSON same schedule + `seriesId, expectedVersion` (no `requestId`) | `K60ClubOpsConsoleContractTests.testEventOpsSeriesUpdateFutureIsPostJSONWithSeriesIDAndExpectedVersionInsteadOfRequestID` | pinned |
| `/api/club/event-ops/cancel` | POST JSON `clubId, activityId, reason, requestId` | `K60ClubOpsConsoleContractTests.testEventOpsCancelIsPostJSONWithClubActivityReasonAndRequestIDOnly` | pinned (money-adjacent: request shape only, risk `.financial`) |
| `/api/club/event-ops/attendance/correct` | POST JSON `clubId, activityId, memberId, arrived, expectedVersion, reason, requestId` | `K60ClubOpsConsoleContractTests.testEventOpsAttendanceCorrectIsPostJSONWithMemberArrivedExpectedVersionReasonAndRequestID` | pinned |
| `/api/club/event-notification/audience-counts` | POST JSON `clubId, activityId` (null when club-wide) | `K60ClubOpsConsoleContractTests.testEventNotificationAudienceCountsIsPostJSONWithClubAndNullableActivityAndKeepsUnknownCounts` | pinned |
| `/api/club/event-notification/preview` | POST JSON `clubId, activityId, audienceType, title, content, channel=IN_APP, requestId=null` | `K60ClubOpsConsoleContractTests.testEventNotificationPreviewIsPostJSONWithAudienceTitleContentInAppChannelAndNullRequestID` | pinned |
| `/api/club/event-notification/status` | POST JSON `campaignId` | `K60ClubOpsConsoleContractTests.testEventNotificationStatusIsPostJSONWithCampaignIDAndDecodesDeliveryCounts` | pinned |
| `/api/club/event-notification/send` | POST JSON `clubId, activityId, channel, audienceType, title, content, requestId` | `K60ClubOpsConsoleContractTests.testEventNotificationSendIsPostJSONWithAudienceTitleContentRequestIDActivityAndInAppChannel` | pinned |
| `/api/club/event-notification/retry` | POST JSON `campaignId` only | `K60ClubOpsConsoleContractTests.testEventNotificationRetryIsPostJSONWithCampaignIDOnlyAndChecksTheSameCampaign` | pinned |
| `/api/club/topics` | POST JSON `id` (club id) | `K60ClubOpsConsoleContractTests.testClubTopicsIsPostJSONWithIDOnlyAndDecodesTopicRows` | pinned |
| `/api/club/topic-setting/detail` | POST JSON `clubId, topicId` | `K60ClubOpsConsoleContractTests.testTopicSettingDetailIsPostJSONWithClubAndTopicIDsAndDecodesTogglesChaptersAndEpoch` | pinned |
| `/api/club/topic-setting/save` | POST JSON `clubId, topicId, coopOpen, pinned, memberOnly` | `K60ClubOpsConsoleContractTests.testTopicSettingSaveIsPostJSONWithClubTopicAndTheThreeToggles` | pinned |
| `/api/club/topic-setting/end` | POST JSON `clubId, topicId, cancellationEpoch` (decimal string) | `K60ClubOpsConsoleContractTests.testTopicSettingEndIsPostJSONWithClubTopicAndDecimalStringCancellationEpoch` | pinned (money-adjacent: request shape only) |
| `/api/club/crm/topic-customers` | POST JSON `clubId, topicId, filter` | `K60ClubOpsConsoleContractTests.testCRMTopicCustomersIsPostJSONWithClubTopicAndFilterAndDecodesSessionRows` | pinned |
| `/api/club/crm/topic-manage-stats` | POST JSON `clubId, topicId, activityId` (null) | `K60ClubOpsConsoleContractTests.testCRMTopicManageStatsIsPostJSONWithClubTopicAndNullableActivityAndDecodesCounters` | pinned |
| `/api/club/topic-node-answer` | POST JSON `clubId, topicId, nodeId` | `K60ClubOpsConsoleContractTests.testTopicNodeAnswerIsPostJSONWithClubTopicAndNodeIDsAndKeepsTheHostAnswer` | pinned |
| `/api/club-compensation/hours/report` | POST JSON `clubId, topicId, hourKind, actualHours` | `K60ClubOpsConsoleContractTests.testCompensationHoursReportIsPostJSONWithClubTopicHourKindAndActualHours` | pinned (money-adjacent: request shape only) |

Slice notes:
- Services driven: `ClubGovernanceService.read` (the `api/club/access/me` preflight is asserted first, as the app sends it) and `ClubGovernanceService.dispatch` through a `ClubGovernanceOfflineTransport` recorder with offline risks `[.administrative, .financial]` (test-only; no release grant or switch changed).
- Fixtures follow the MP list fields: customers (`displayName`, `avatar`, `lastTopicName`, `lastVisitDate`, `remark`, counts), customer detail records (`topicId`, `title`, `dayText`, `monthText`, `tone`, `statusLabel`), event-ops roster (`phone`, `memberId`, `correctionVersion`), notify audience counts/campaign counters. `ClubGovernanceValue` is lossless apart from the contact/auth strip list, so every MP field survives; no Core model changed.
- Negative pins: invalid CRM filter, duplicate tags, a 1-character cancel reason, an event audience without an activity, an integer cancellation epoch and an unknown hour kind are refused before send.
- 4 Swift traps + 12:40 rules checked by hand: no `await` inside assert/unwrap autoclosures, no `hash/description/name` properties, `try APIConfiguration(...)` in throwing helpers, `ClubGovernanceSession`/`ClubGovernanceCommand` inits called with `try`, bodies compared as `[String: ClubGovernanceValue]`; `dispatch` is internal → `@testable`; `ClubOpsCustomerListPresentation.pageSize` and `ClubTopicCustomerFilter.options` grepped (public). JSON literals contain no `"#`. Not compiled (no toolchain in the cloud).

## Slice 17 (11-29): club operations, badges, role receipts, membership, event ops (MP `pages/club/create`, `edit`, `manage`, `badges`, `roles`, `registrations`, `activity/baoming` waitlist + host), 22 paths

| path | method | test | status |
|---|---|---|---|
| `/api/club/create` | POST JSON `name, logo, cover, description, clubType, activityPrefs, city, address, keywords, style` | `K60ClubOperationsContractTests.testClubCreateIsPostJSONWithDraftFieldsAndDecodesClubIDAndPendingReview` | pinned (`ClubOperationsService.dispatch`; clubId, `status 0` → pendingReview, msg) |
| `/api/club/update-mine` | POST JSON `id` + display fields + owner `operationConfigUpdated, prioritySignupEnabled, memberReservedQuota, joinPolicy` | `K60ClubOperationsContractTests.testClubUpdateMineIsPostJSONWithIDAndOwnerOperationFields` | pinned |
| `/api/club/open-settings/public-visible` | POST JSON `id, publicVisible` | `K60ClubOperationsContractTests.testOpenSettingsPublicVisibleIsPostJSONWithIDAndFlagAndDecodesSavedValue` | pinned (saved value read back from `data`; missing value stays outcome-unknown) |
| `/api/club/open-settings/member-post` | POST JSON `id, memberPostAllowed` | `K60ClubOperationsContractTests.testOpenSettingsMemberPostIsPostJSONWithIDAndFlagAndDecodesSavedValue` | pinned |
| `/api/club/set-member-role` | POST JSON `clubId, memberId, role` | `K60ClubOperationsContractTests.testSetMemberRoleIsPostJSONWithClubMemberAndRole` | pinned |
| `/api/club/name-check` | POST JSON `name` (trimmed) | `K60ClubOperationsContractTests.testNameCheckIsPostJSONWithTrimmedNameAndDecodesTakenReason` | pinned (`available`, `reason`; blank name sends nothing) |
| `/api/club/badge/list` | POST JSON `id` | `K60ClubBadgeContractTests.testBadgeListIsPostJSONWithClubIDAndKeepsNameDescriptionAndIcon` | pinned (`ClubBadgeManagementService`; badgeCode, badgeName, badgeDesc, iconUrl, clubId; code-less rows dropped) |
| `/api/club/badge/create` | POST JSON `clubId, badgeName` + `X-Club-Badge-Request-Id`, `X-Club-Badge-Source-SHA256` | `K60ClubBadgeContractTests.testBadgeCreateIsPostJSONWithNameAndIdempotencyHeadersAndDecodesCreatedReceipt` | pinned |
| `/api/club/badge/grant` | POST JSON `clubId, memberId, badgeCode` + request headers | `K60ClubBadgeContractTests.testBadgeGrantIsPostJSONWithClubMemberAndCodeAndDecodesGrantedReceipt` | pinned |
| `/api/club/badge/original-receipt` | POST JSON `clubId, requestId, operation, sourceSHA256` | `K60ClubBadgeContractTests.testBadgeOriginalReceiptIsPostJSONWithRequestIdentityAndDecodesTerminalState` | pinned (UNKNOWN stays an em dash) |
| `/api/club/roles/assign-receipt` | POST JSON `clubId, targetMemberId, requestId, roleCode, expiresAtEpochMs:null` | `K60ClubMembershipContractTests.testRolesAssignReceiptIsPostJSONWithOriginalIdentityAndDecodesAppliedAssignment` | pinned (`ClubRoleAssignmentClient`; assignmentId, version, auditId, appliedAt) |
| `/api/club/roles/revoke-receipt` | POST JSON `clubId, assignmentId, targetMemberId, version, requestId, roleCode, reasonSHA256` | `K60ClubMembershipContractTests.testRolesRevokeReceiptIsPostJSONWithAssignmentVersionAndReasonHashAndDecodesApplied` | pinned (`ClubRoleRevocationClient`) |
| `/api/club/quit` | POST JSON `id` | `K60ClubMembershipContractTests.testClubQuitIsPostJSONWithIDAndDecodesLeftAndNotMember` | pinned (`Adapt3ClubBackendClient.leave`; `已退出` / `未加入` / owner refusal code 500) |
| `/api/club/open-settings/welcome-note` | POST JSON `id, welcomeNote` (trimmed) | `K60ClubMembershipContractTests.testOpenSettingsWelcomeNoteIsPostJSONWithTrimmedNoteAndRequiresMatchingReadBack` | pinned (applied only when `data.welcomeNote` equals the sent text) |
| `/api/club/admission/receipt` | POST JSON `clubId, requestId, action, payloadSHA256` | `K60ClubMembershipContractTests.testAdmissionReceiptIsPostJSONWithOriginalRequestAndDecodesMembershipState` | pinned (`ClubActionService.recover`; state, membershipState; no query without original-receipt support) |
| `/api/club/event-ops/waitlist/status` | POST JSON `activityId, ticketId` | `K60ClubEventOpsContractTests.testWaitlistStatusIsPostJSONWithActivityAndTicketAndDecodesOfferAndHostReservation` | pinned (`RegistrationWaitlistService`; state, eligibilityState, waitlistJoinAllowed, offerExpiresAt, offerToken, reservationState → host card text) |
| `/api/club/event-ops/waitlist/join` | POST JSON `activityId, ticketId` | `K60ClubEventOpsContractTests.testWaitlistJoinIsPostJSONWithActivityAndTicketAndReturnsWaitingRowID` | pinned (row for another member rejected) |
| `/api/club/event-ops/waitlist/cancel` | POST JSON `activityId, ticketId` | `K60ClubEventOpsContractTests.testWaitlistCancelIsPostJSONWithActivityAndTicketAndDecodesBooleanData` | pinned (refusal keeps code + msg) |
| `/api/club/event-ops/host/request` | POST JSON `activityId, ticketId` | `K60ClubEventOpsContractTests.testHostRequestIsPostJSONWithActivityAndTicketAndDecodesReservationState` | pinned (`PlayerGapService.requestHost`) |
| `/api/club/event-ops/series/original-result` | POST JSON original series fields (`clubId, topicId, recurrenceType, startDate, startTime, occurrenceCount, customDates, capacity, defaultLeadMemberId, waitlistEnabled, offerMinutes, requestId`) | `K60ClubEventOpsContractTests.testSeriesOriginalResultIsPostJSONWithOriginalFieldsAndDecodesAppliedSeriesAndOccurrences` | pinned (`ClubSeriesOriginalResultReader`; APPLIED series + occurrences, UNKNOWN keeps the original requestId) |
| `/api/club/topic-registrations` | POST JSON `clubId, topicId` | `K60ClubEventOpsContractTests.testTopicRegistrationsIsPostJSONWithClubAndTopicAndDecodesTicketsAndRegistrants` | pinned (`ClubGovernanceService` → `ClubEnrollmentRoster`: tickets, capacity, deadline, registrants, paid / refundable counts) |
| `/api/club-compensation/editions` | POST JSON `clubId` | `K60ClubEventOpsContractTests.testCompensationEditionsIsPostJSONWithClubIDAndKeepsEditionRows` | pinned |

No Core model change was needed: every field the MP pages show was already decoded. `swiftc` was not run (no compiler in the cloud); every Core symbol was checked by grep for its signature, `throws` and `async`, and the 4 Swift traps of the 03:10 section were avoided.

## Slice 18 (11-29): `api/v1/community` governance, reports, feed reads, v1 post / comment actions (MP `pages/square/detail`, `pages/mylike/mylike`, `subpackageMember/appeal-mine`, `report-mine`) — 19 paths

| path | method | test | status |
|---|---|---|---|
| `/api/v1/community/me/enforcements` | GET `limit=30, cursor` | `K60CommunityGovernanceContractTests.testEnforcementsIsGetWithLimitThirtyAndCursorAndDecodesTypeRuleStatusAppeal` | pinned (enforcement_type, rule_code, status, appeal_status → canRequestReview) |
| `/api/v1/community/notifications` | GET `limit=50` | `K60CommunityGovernanceContractTests.testNotificationsIsGetWithLimitFiftyAndDecodesUnreadPostActionAndPublicNote` | pinned (post_id, read_at → unread, payload_json string or object → action, publicNote only for REPORT_STAGE_*) |
| `/api/v1/community/notification-preferences` | GET (no query); PATCH JSON only the changed switch (`interactionEnabled` / `mentionEnabled` / `socialEnabled`) | `K60CommunityGovernanceContractTests.testNotificationPreferencesIsGetThenPatchWithOnlyChangedSwitch` | pinned |
| `/api/v1/community/appeals` | POST JSON `enforcementId, reason` (trimmed)`, evidenceAssetIds` (empty)`, requestId` (`appeal-…`) | `K60CommunityGovernanceContractTests.testAppealIsPostWithEnforcementTrimmedReasonEmptyEvidenceAndRequestID` | pinned |
| `/api/v1/community/notifications/{}/read` | POST JSON `requestId` (`notification-read-…`) | `K60CommunityGovernanceContractTests.testNotificationReadIsPostOnNotificationIDWithRequestIDOnly` | pinned |
| `/api/v1/community/posts/{}/comments/{}/approve` | POST JSON `expectedVersion, requestId` (`comment-approve-…`) | `K60CommunityGovernanceContractTests.testCommentApproveIsPostWithExpectedVersionAndRequestID` | pinned (grant-gated; post author + PENDING only) |
| `/api/v1/community/posts/{}/comments/{}` | DELETE JSON `expectedVersion, requestId` | `K60CommunityGovernanceContractTests.testVersionedOwnCommentDeleteIsDeleteWithExpectedVersionAndRequestID` | pinned (communityV1 own comment; legacy stays `api/comment/delete`) |
| `/api/v1/community/capabilities` | GET (no query) | `K60CommunityReportContractTests.testCapabilitiesIsGetWithoutQueryAndDecodesReportingPolicyAndReasonLabels` | pinned (reporting.policyVersion, targetTypes, reasonCodes, reasons[].code/label/priority/firstResponseMinutes/emergency, anonymityPolicy, emergencyGuidanceCode) |
| `/api/v1/community/reports` | POST JSON `targetType, targetId, reasonCode, policyVersion, description` (trimmed)`, evidenceAssetIds` (empty)`, requestId` | `K60CommunityReportContractTests.testReportIsPostJSONWithTargetReasonPolicyDescriptionEmptyEvidenceAndRequestID` | pinned (receipt id, stage, publicStage, decisionSummary) |
| `/api/v1/community/feeds/{}` | GET `limit, cursor, cursorScore, keyword, cityCode` (NEARBY) | `K60CommunityFeedContractTests.testFeedIsGetOnModeWithLimitCursorScoreAndCityAndDecodesPostCard` | pinned (body, author nickname/avatar, likeCount, commentCount, viewerLiked, viewerBookmarked, media images, poiName, cityCode, publishedAt, ACTIVITY reference title, hasMore, nextCursor + score) |
| `/api/v1/community/me/posts` | GET `limit, cursor` | `K60CommunityFeedContractTests.testMyPostsIsGetWithLimitAndCursorAndRequiresBooleanHasMore` | pinned (missing `hasMore` → malformed) |
| `/api/v1/community/me/bookmarks` | GET `limit` (first page) | `K60CommunityFeedContractTests.testMyBookmarksIsGetWithLimitOnlyOnFirstPageAndDecodesSavedPost` | pinned |
| `/api/v1/community/posts/{}/comments` | GET `limit=50` | `K60CommunityFeedContractTests.testPostCommentsIsGetWithLimitFiftyAndDecodesThreadReplyAndCounts` | pinned (body, author nickname/avatar, like_count, viewer_liked, create_time, version, parent_id, root_id, replied_to_member_id → reply name; root-thread cursor) |
| `/api/v1/community/posts/{}/comments` | POST JSON `body` (trimmed)`, clientRequestId`, reply adds `parentId` | `K60CommunityActionContractTests.testCommentIsPostCommentsWithTrimmedBodyAndClientRequestIDAndReplyCarriesParentID` | pinned (`SquareCommunityActionAccess` with a viewer-bound approval) |
| `/api/v1/community/posts/{}/actions` | POST JSON `actionType` (LIKE / BOOKMARK)`, requestId, source=APP_SQUARE` | `K60CommunityActionContractTests.testPostLikeIsPostActionsWithTypeRequestIDAndAppSquareSource` | pinned |
| `/api/v1/community/posts/{}/actions/LIKE` | DELETE JSON `requestId` | `K60CommunityActionContractTests.testPostUnlikeIsDeleteOnActionsLikeWithRequestIDOnly` | pinned |
| `/api/v1/community/posts/{}/actions/BOOKMARK` | DELETE JSON `requestId` | `K60CommunityActionContractTests.testBookmarkAddIsPostActionsAndRemoveIsDeleteOnActionsBookmark` | pinned |
| `/api/v1/community/comments/{}/actions` | POST JSON `requestId` | `K60CommunityActionContractTests.testCommentLikeIsPostCommentActionsAndUnlikeIsDeleteOnActionsLike` | pinned |
| `/api/v1/community/comments/{}/actions/LIKE` | DELETE JSON `requestId` | `K60CommunityActionContractTests.testCommentLikeIsPostCommentActionsAndUnlikeIsDeleteOnActionsLike` | pinned |

No Core model change was needed: every field the MP square detail, 收藏 list, appeal and report pages show is already decoded (`SquarePost`, `SquareComment`, `SquareEnforcement`, `SquareGovernanceNotification`, `SquareReportPolicy`, `SquareReportReceipt`). No money path. `swiftc` was not run; every Core symbol was grepped for its signature (`throws`, `async`, `@MainActor`, internal vs public under `@testable`), no `await` inside an assertion, no `try` right of an operator, no `"#` inside a raw string, and all type names are new in the module.

## Slice 19 (11-29): channel board, progress overview, channel progress privacy (`NativeChannelProgressService`, `NativeProgressPrivacyService` CHANNEL target) — 10 paths

| path | method | test | status |
|---|---|---|---|
| `/api/channel/{}/board` | GET (no query) | `K60ChannelBoardContractTests.testBoardDefinitionsIsBareGetAndDecodesBoardRows`, `testBoardDefinitionsHiddenListIsMalformed` | pinned (board_key, title, metric, period, scope, subject_type, team_rollup, row_limit, revision, topic_id, activity_id, filter_schema_json; hidden list → malformed) |
| `/api/channel/{}/progress/overview` | GET (no query) | `K60ChannelBoardContractTests.testProgressOverviewIsBareGetAndDecodesMembersAndTeams`, `testProgressOverviewForAnotherChannelIsMalformed` | pinned (channel_id, topic_id, activity_id, revision, as_of, members total/total_capped/completed/avg_percent, teams team_id/rollup/required/done/completed) |
| `/api/channel/{}/board/{}` | (prefix) | `K60ChannelBoardContractTests.testBoardPageWithInvalidKeyIsNotSent` | pinned (key outside `^[a-z][a-z0-9_]{0,31}$` → `.invalid`, nothing sent) |
| `/api/channel/{}/board/{}/top` | GET `limit, period` (filters never sent) | `K60ChannelBoardContractTests.testBoardTopIsGetWithPeriodAndLimitOnlyAndDecodesRowsAndMe` | pinned (revision, as_of, board_key, period_key, next_cursor, has_more; rows + me: subject_type/id, play_instance_id, fact_source, unit, required, done, completed, percent, display_name, metric, metric_value, rank, rank_known) |
| `/api/channel/{}/board/{}/detail` | GET `cursor, filter[completed], filter[team_id], limit, period` | `K60ChannelBoardContractTests.testBoardDetailIsGetWithCursorAndFilterFieldsAndDecodesLastPage` | pinned (null rank + `NO_COMPLETED_EFFORT` me row stays nil, never 0) |
| `/api/channel/{}/board/{}/me/best` | GET `period` | `K60ChannelBoardContractTests.testBoardMeBestIsGetWithPeriodOnlyAndDecodesRow` | pinned |
| `/api/channel/{}/board/{}/me/recent` | GET `cursor, limit, period` | `K60ChannelBoardContractTests.testBoardMeRecentIsGetWithPeriodLimitCursorAndDecodesPage` | pinned |
| `/api/channel/{}/board/{}/version` | GET (no query) | `K60ChannelBoardContractTests.testBoardVersionIsBareGetAndDecodesRevision` | pinned (visible, revision, as_of) |
| `/api/channel/{}/progress/privacy` | GET (no query); POST JSON `request_id, aggregate_scope, expected_revision` | `K60ChannelBoardContractTests.testChannelProgressPrivacyReadIsBareGetAndDecodesChannelSnapshot`, `testChannelProgressPrivacyWriteIsJSONPostWithExpectedRevisionAndDecodesReceipt` | pinned (snapshot actor_id, scope_type, scope_id, aggregate/detail scope, board_enabled, revision, updated_at, is_default, can_write, aggregate_verified; receipt payload_hash, outcome, reason, applied_revision) |
| `/api/channel-platform/admission/requests/{}` | GET (no query, no body) | `K60ChannelPlatformAdmissionContractTests.testAdmissionReceiptIsBareGetOnRequestIDAndDecodesAppliedRow`, `testAdmissionReceiptForAnotherRequestIDIsRejected`, `testAdmissionUnknownReceiptMustNotCarryOperationOrResult`, `testAdmissionReceiptWithPathCharactersIsNotSent` | pinned via `ChannelAdmissionGovernanceClient.recover` (request_id echo, state, operation, result application_id/status/guild_kind/guild_id; UNKNOWN with operation → rejected; `/` in id → not sent) |

No Core model change: the MP has no channel board page (the club detail 排行 tab uses `/api/club/leaderboard`, owned by slice 15), and every field the native board shows is decoded. No money path. `swiftc` was not run; every Core symbol was grepped for its signature and the 03:10 / 12:40 traps were avoided.

## Slice 20 (11-29): free-explore bundle (MP `subpackageMember/free-explore/index` 自由探索权益), external-game play leftovers, coupon usability — 18 paths

| path | method | test | status |
|---|---|---|---|
| `/api/free-explore/bundle/catalog` | GET `topicId` | `K60FreeExploreBundleContractTests.testCatalogIsGetWithTopicIDAndDecodesChaptersAndStores` | pinned (`FreeExploreLaunchService`; topicName, productType 2, saleEnabled, reservationEnabled, chapter name/termsMode/unitsPerHolder, store offerId/merchantName/validEnd/available, missing `available` → false) |
| `/api/free-explore/bundle/order` | GET `registrationId` | `K60FreeExploreBundleContractTests.testOrderIsGetWithRegistrationIDAndDecodesUnitsReservationsChaptersExitCasesAndFulfilledMerchants`, `testOrderWithoutFulfilledMerchantsKeyStillDecodesEmpty` | pinned + **model fix** (MP `detail.fulfilledMerchants` 已使用的商家 was dropped; `FreeExploreLaunchOrder.Bundle.fulfilledMerchants` added, absent → empty) |
| `/api/free-explore/bundle/order/refund-quote` | GET `registrationId` | `K60FreeExploreBundleContractTests.testRefundQuoteIsGetWithRegistrationIDAndDecodesServerDisplayValues` | pinned (route, amount, totalValue, remainingValue, remainingRatio as server strings, afterSalesForMerchantBreach, reason, policyVersion; a quote is not a refund) |
| `/api/free-explore/bundle/reservation/receipt` | GET `idempotencyKey` | `K60FreeExploreBundleContractTests.testReservationReceiptIsGetWithIdempotencyKeyOnlyAndDecodesReservation` | pinned |
| `/api/free-explore/bundle/reservation` | POST JSON `registrationId, unitId, offerId, startAt (epoch ms), idempotencyKey` | `K60FreeExploreBundleContractTests.testReservationIsJSONPostWithExactKeysWhenDispatchAllowed`, `testReservationIsNotSentWhileDispatchIsOff` | pinned (booking, not money; off by default → `.disabled`, nothing sent) |
| `/api/free-explore/bundle/order/receipt` | GET `requestId` | `K60FreeExploreBundleContractTests.testOrderReceiptIsGetWithRequestIDAndDecodesFoundOrderView` | pinned (`BundleAPIClient`; FOUND order view: paidAmount, unitCode, balance counts, policy freeCancelHours, exitCases exitedOfferId) |
| `/api/free-explore/bundle/reservation/{}/cancel-quote` | GET `useWaiver` | `K60FreeExploreBundleContractTests.testCancelQuoteIsGetOnReservationPathWithUseWaiverAndDecodesExpectedOutcome` | pinned (outcome, expectedOutcome `WAIVED:yyyy-MM`, waiverMonth, canCancel, asOf) |
| `/api/free-explore/bundle/reservation/{}/cancel` | POST JSON `useWaiver, expectedOutcome` | `K60FreeExploreBundleContractTests.testCancelIsJSONPostWithUseWaiverAndExpectedOutcomeOnly` | pinned (write gate opened in the test only) |
| `/api/free-explore/bundle/exit-options` | GET `registrationId, unitId` | `K60FreeExploreBundleContractTests.testExitOptionsIsGetWithRegistrationAndUnitAndDecodesTargets` | pinned (merchantExited, targets offerId/merchantName/validEnd, refundSubmissionAvailable) |
| `/api/free-explore/bundle/exit-decision` | POST JSON `unitId, decision, targetOfferId, idempotencyKey` | `K60FreeExploreBundleContractTests.testExitDecisionSwapIsJSONPostWithUnitDecisionTargetAndKey` | pinned (MP 更换商家 swap only; REFUND_UNFULFILLED not sent) |
| `/api/free-explore/bundle/voucher/appeal` | POST JSON `registrationId, unitId, reasonCode, note, evidenceRefs, idempotencyKey`; GET `registrationId` | `K60FreeExploreBundleContractTests.testVoucherAppealIsJSONPostWithExactKeysAndDecodesAppeal`, `testVoucherAppealListIsGetWithRegistrationIDAndDecodesItems` | pinned (`BundleAppealHTTPClient`, not composed in shipped app; status, applyState, decisionReason, version) |
| `/api/free-explore/bundle/voucher/appeal/receipt` | GET `idempotencyKey` | `K60FreeExploreBundleContractTests.testVoucherAppealReceiptIsGetWithIdempotencyKeyAndDecodesFound` | pinned |
| `/api/free-explore/bundle/order/refund` | GET `registrationId`; POST JSON `registrationId, unitIds, idempotencyKey, expectedRoute, expectedAmount` (money) | `K60FreeExploreBundleContractTests.testRefundProgressIsGetWithRegistrationIDAndDecodesState`, `testRefundApplyCarriesQuoteVerbatimAndIsNeverSentWhileMoneyGateIsClosed` | pinned (progress state/refundNo, PROCESSING ≠ refunded; apply: command carries the quote route/amount verbatim, `BundleMoneyWriteGate.allowsRefundApply` false → `.disabled`, nothing sent) |
| `/api/external-game/catalog/{}` | GET (no query) | `K60ExternalGamePlayContractTests.testCatalogDetailDecodesFactThenPackageIsSignedGetOnDownloadPath`, `testCatalogDetailFieldsDecodeFromTheSameFixture`, `testCatalogDetailWithInvalidGameIDIsNotSent` | pinned (submissionId, gameId, version, name, author, summary, contentRating, permissions, allowedDomains, sha256, monetization, packageBytes, fileCount, downloadPath, downloadExpiresAt) |
| `/api/external-game/catalog/{}/package` | GET signed `t` from `downloadPath` | `K60ExternalGamePlayContractTests.testCatalogDetailDecodesFactThenPackageIsSignedGetOnDownloadPath`, `testPackageOutsideTheCatalogPrefixIsNotSent` | pinned (archive must carry manifest + files; foreign host → not sent) |
| `/api/external-game/sessions/{}/result` | POST JSON `nonce, passed, score?, durationMs, resultDigest, resultSignature` | `K60ExternalGamePlayContractTests.testSessionResultIsPostJSONOnSessionPathWithSignedFieldsAndDecodesOutcome`, `testSessionResultWithoutScoreOmitsTheScoreKey` | pinned (sessionId, gameId, nodeId, passed, score, xpAwarded, medalRank, nodeCompleted, trafficEligible, fraudReason, replayed) |
| `/api/coupon/usability` | POST, no body | `K60CouponUsabilityContractTests.testUsabilityIsBodylessPostAndDecodesRowsReasonsAndFace`, `testUsabilityBusinessErrorIsThrownNotEmpty` | pinned (historyId → id, name trimmed, usable, reason, face amount; deduction stays 0; row without historyId dropped) |

Slice notes:
- Not pinned, no Core sender: `api/free-explore/bundle/shelf` (`UnavailableBundleShelfClient`), `api/free-explore/bundle/transfer` (catalog string only), `api/external-game/submissions/{}` (granted, no reader calls it). `api/external-game/orders*` stay money writes behind `ReleaseMoneyWriteSwitch`.
- Model fix: `Core/FreeExploreLaunchContracts.swift` `FreeExploreLaunchOrder.Bundle.fulfilledMerchants` (additive, `decodeIfPresent ?? []`). The native page does not show 已使用的商家 yet → `mp-mine` (MP section `detail.fulfilledMerchants` → 商家评价 buttons).
- `swiftc` was not run; every Core symbol was grepped for its signature (`throws`, `async`, `@MainActor`, internal under `@testable`: `FreeExploreLaunchReservationCommand.fingerprint`, `ExternalGameSessionTicket` memberwise init). No `await` inside an assertion, no `try` inside an array literal, no `"#` inside a raw string, new type names only.

## Slice 21 (11-29): channel management, channel member state / op-log / members, CITY original receipts and acquisition quote, fund preflight — 24 paths

| path | method | test | status |
|---|---|---|---|
| `/api/channels/{}` | GET (no query); PATCH JSON changed keys of `name, topic, visibility, slowmode_sec` + `expected_version, reason, request_id`, header `X-Audit-Log-Reason`; DELETE JSON `expected_version, reason, request_id` | `K60ChannelManagementContractTests.testDetailIsBareGetOnChannelPathAndDecodesManagementFields`, `testEditIsPatchOnChannelPathWithOnlyChangedKeysAndAuditReason`, `testDeleteIsDeleteOnChannelPathWithVersionAndDecodesPurgeAt`; `K60ChannelMemberStateContractTests.testMemberStateReadsDetailThenPostsOneFieldWithRequestIDAndSettlesApplied` (`my_state`) | pinned (id, guild_kind/guild_id, parent_id, kind, name, topic, position, is_default, status, version, perm_version, visibility, slowmode_sec, archive_reason, member_count, member_count_capped, my_permissions_list; applied request_id/state/id/version/status/name/replayed/purge_at; `my_state` pinned/hidden/muted/permanent_muted/muted_until) |
| `/api/channels/\(channelID` | same route (intent interpolation `NativeChannelManagementIntent.path`) | `K60ChannelManagementContractTests.testEditIsPatchOnChannelPathWithOnlyChangedKeysAndAuditReason` | pinned (`intent.path == "api/channels/9012"`) |
| `/api/channels/{}/archive` | POST JSON `archived (1/0), expected_version, reason, request_id` | `K60ChannelManagementContractTests.testArchiveIsPostOnArchivePathWithArchivedFlag` | pinned (status 1 after archive; system-archived `club_closed` cannot be unarchived, nothing built) |
| `/api/channels/{}/restore` | POST JSON `expected_version, reason, request_id` after GET `api/guilds/{kind}/{id}/channels/manage` | `K60ChannelManagementContractTests.testRestoreIsPostOnRestorePathAfterManagerInventoryRead` | pinned (recoverable, purge_at; one POST) |
| `/api/channels/{}/permissions` | GET (no query) | `K60ChannelManagementContractTests.testPermissionsIsBareGetAndDecodesOverwrites` | pinned (channel_id, version, perm_version, overrides target_type/target_id/allow_bits/deny_bits/note) |
| `/api/channels/{}/effective/{}` | GET (no query), own member id | `K60ChannelManagementContractTests.testEffectivePermissionsIsGetOnOwnMemberAndDecodesMask` | pinned (channel_id, member_id, permissions mask, permissions_list, version; another member → invalidSource) |
| `/api/channels/{}/permissions/{}/{}` | PUT JSON `allow_bits, deny_bits, note, expected_version, expected_perm_version, reason, request_id`; DELETE JSON `expected_version, expected_perm_version, reason, request_id` | `K60ChannelManagementContractTests.testPermissionOverwritePutAndDeleteUseTargetPathAndBothCASVersions` | pinned (version+1, perm_version+1, audit_id, inherited, deleted) |
| `/api/channels/{}/permissions/{}/\(parts` | same route (final-forward check interpolation) | `K60ChannelManagementContractTests.testPermissionOverwritePutAndDeleteUseTargetPathAndBothCASVersions` | pinned (path `/api/channels/9012/permissions/1/0`) |
| `/api/channel-platform/requests/{}` | GET (no query, no body) | `K60ChannelManagementContractTests.testMetadataReceiptIsBareGetOnChannelPlatformRequestPath` | pinned (APPLIED + result → applied; PENDING → pending) |
| `/api/channel-platform/requests` | (prefix of the above) | same | pinned |
| `/api/channel-platform/governance/requests/{}` | GET (no query) | `K60ChannelManagementContractTests.testGovernanceReceiptIsBareGetAndNotFoundMayOmitRequestID` | pinned (NOT_FOUND without request_id → notFound; `result_redacted` → appliedRedacted) |
| `/api/channels/{}/op-log` | GET `limit=50`, next page `limit, before_id` | `K60ChannelMemberStateContractTests.testOpLogIsGetWithLimitThenBeforeIDAndDecodesLifecycleRows`, `testOpLogRowFromAnotherChannelIsMalformed` | pinned (`NativeChannelAuditFlow` `.lifecycle`: id, channel_id, action, from_status, to_status, operator_id, request_id, reason, create_time string or number; has_more, next_cursor) |
| `/api/channels/{}/member-state` | POST JSON `request_id` + exactly one of `pinned / hidden / muted` (0/1) | `K60ChannelMemberStateContractTests.testMemberStateReadsDetailThenPostsOneFieldWithRequestIDAndSettlesApplied` | pinned (APPLIED receipt channel_id, member_id, pinned, hidden, muted, permanent_muted; journal cleared; detail re-read) |
| `/api/channels/member-state-requests/{requestId}` | GET (no query, no body) | `K60ChannelMemberStateContractTests.testMemberStateReceiptIsBareGetOnRequestPathAfterATimedOutWrite` | pinned (timed-out POST stays pending; one receipt read settles it, no second POST) |
| `/api/channels/{}/members` | GET `limit=50`, next page `limit, cursor` | `K60ChannelMemberStateContractTests.testMembersIsGetWithLimitThenCursorAndDecodesMemberIDAndNickname`, `testMembersWithHasMoreButNoCursorIsDropped` | pinned (`NativeChannelMentionTargets`: member_id string or number, nickname → name, falls back to id; has_more, next_cursor) |
| `/api/city-game/{}/request/{}` | GET (no query, no body) | `K60CityOriginalReceiptContractTests.testEachDomainReceiptIsBareGetOnDomainRequestPathAndCompleteIsObserved` | pinned (`CityOriginalReceiptReader`: requestId, requestStatus COMPLETE/UNKNOWN; 409 COMPLETE is a business outcome; 404 → unavailable; other id → unverified; revoked grant / `/` in id → nothing sent) |
| `/api/city-game/team-participation/request/{}` | GET (no query) | `K60CityOriginalReceiptContractTests.testEachDomainReceiptIsBareGetOnDomainRequestPathAndCompleteIsObserved`, `testRevokedGrantOrPathCharactersSendNothing` | pinned |
| `/api/city-game/action-budget/request/{}` | GET (no query) | `K60CityOriginalReceiptContractTests.testEachDomainReceiptIsBareGetOnDomainRequestPathAndCompleteIsObserved`, `testBusinessRejectionIsCompleteAndOutcomeUnknownStaysUnknown` | pinned |
| `/api/city-game/acquisition/request/{}` | GET (no query) | `K60CityOriginalReceiptContractTests.testEachDomainReceiptIsBareGetOnDomainRequestPathAndCompleteIsObserved`, `K60CityAcquisitionQuoteContractTests.testRequestReceiptIsBareGetOnRequestUUIDAndDecodesNotExecutedQuote`, `testRequestReceiptBusinessRejectionCarriesErrorCodeWithoutQuote` | pinned (`CityAcquisitionService.receipt`: requestId, COMPLETE, effectsStatus NOT_EXECUTED + quote; 409 → errorCode, no quote) |
| `/api/city-game/acquisition/quote/{}` | GET (no query), lowercase UUID | `K60CityAcquisitionQuoteContractTests.testQuoteIsBareGetOnLowercaseQuoteIDAndDecodesThePricedTerms`, `testQuoteWithUppercaseOrForeignIDIsNotSentAndMismatchedQuoteIsRejected` | pinned (quoteId, confirmRequestId, quoteHash, point/round ids, pointCost, actionCost, termSeconds, pointsBalanceAtQuote, actionsRemainingAtQuote, payerMemberId, merchantId, placeId, evidenceAcceptanceReason, policies, writeApproved, expired; CONFIRM command carries quoteId/quoteHash/confirmed) |
| `/api/fund/preflight` | (prefix; `bank-withdrawal`) POST JSON `requestId, amount, realname, bankName, bankAccount, mobilephone` | `K60FundPreflightContractTests.testPreflightIsPostJSONWithAmountAndBankFieldsAndDecodesTheChallenge`, `testRejectedBusinessCodeIsSurfacedOnlyWhenRecognized` | pinned, money: request shape only (challengeId, amount, currency, accountMask, phoneMask, question, riskLevel, safetyMessages; unknown outcome stays journaled) |
| `/api/fund/preflight/{}` | POST `{challengeId}/confirm` JSON `challengeToken` only | `K60FundPreflightContractTests.testConfirmIsPostOnChallengePathWithTokenOnlyAndUnconfirmedAnswerNeverCreates` | pinned, money: request shape only (non-CONFIRMED answer → malformed, `api/withdrawal/create` never sent) |
| `/api/fund/preflight/{}/reject` | POST JSON `challengeToken` only | `K60FundPreflightContractTests.testRejectIsPostOnChallengePathWithTokenOnlyAndClearsThePendingRecord` | pinned, money: request shape only (REJECTED clears the journal, no create) |
| `/api/channels/{}/permissions/{}` | (prefix of the overwrite path) | `K60ChannelManagementContractTests.testPermissionOverwritePutAndDeleteUseTargetPathAndBothCASVersions` | pinned |

Slice notes:
- Real Core senders only: `NativeChannelManagementHTTPService` (through a recording `NativeChannelManagementDispatching`), `NativeChannelAuditFlow`, `NativeChannelPersonalStateFlow`, `NativeChannelMentionTargets`, `CityOriginalReceiptReader`, `CityAcquisitionService` behind `CityAcquisitionTransport`, `BankWithdrawalAdapter`. No Core model change: every field the native channel settings, member list and acquisition sheet show is decoded. The MP has no channel management page (channels are app-only), so fixtures follow the Core decoders.
- Money: fund preflight is request shape only with a synthetic transport; `enableReviewedWrites` is set on the test adapter only, no release switch changed, and create is never answered.
- Already pinned under another placeholder spelling (receipt rows `{id}` in slices 6/18): `api/v1/community/posts/{}`, `/revisions`, `/publish`, `/location`, `/comments/{}`, `reference-options/{}`.
- `swiftc` was not run; every Core symbol was grepped for its signature (`throws`/`async`/`@MainActor`, `APIConfiguration` throws, `OperationEndpointApproval` throws). No `await` inside an assertion, no `hash`/`description`/`name` test properties, no `"#` in a raw string, new type names only.

## Slice 22 (11-29): channel governance receipts, city node detail / completion / merchant node, walking target, circle-theme offers and card, CITY acquisition titles and command, game action receipt, open prefixes — 27 paths

| path | method | test | status |
|---|---|---|---|
| `/api/channel-platform/governance/moderation/requests/{}` | GET (no query, no body), original lowercase request id | `K60ChannelGovernanceReceiptContractTests.testModerationReceiptIsBareGetOnRequestPathAndAppliedSettlesWithoutSecondPost`, `testModerationReceiptNotFoundWithRetryFlagResendsTheOriginalBytesOnly`, `testModerationReceiptPendingOrNotFoundWithoutFlagNeverResends` | pinned (`NativeChannelModerationFlow`: APPLIED + result → action_id, action_type, scope_type/scope_id, expires_at, journal cleared, no second POST; NOT_FOUND + `retry_with_original_request` → identical original bytes to `api/im/moderation/timeout`; PENDING / no flag → unknown, nothing sent) |
| `/api/channel-platform/governance/moderation/requests` | (prefix of the above) | same | pinned |
| `/api/channel-platform/governance/reports/requests/{}` | GET (no query, no body), `submit_request_id` UUID | `K60ChannelGovernanceReceiptContractTests.testReportReceiptIsBareGetOnRequestPathAndAcknowledgesTheDigestBoundReport`, `testReportReceiptWithAnotherDigestStaysUnknownAndNotFoundRetryResendsOriginalBytes` | pinned (`NativeChannelReportFlow`: state, request_id, reporter_member_id, target_type MESSAGE, target_id, channel_id, body_digest = SHA-256 of the original `api/im/report` body, report_id, audit_task_id, status → acknowledged; digest mismatch → unknown; NOT_FOUND + flag → same bytes) |
| `/api/channel-platform/governance/reports/requests` | (prefix of the above) | same | pinned |
| `/api/channel-platform/governance/requests` | (prefix of `/{}`, slice 21) | `K60ChannelManagementContractTests.testGovernanceReceiptIsBareGetAndNotFoundMayOmitRequestID` | pinned |
| `/api/channel-platform/admission/requests` | (prefix of `/{}`) | `K60ChannelPlatformAdmissionContractTests.testAdmissionReceiptIsBareGetOnRequestIDAndDecodesAppliedRow` | pinned |
| `/api/channels/\(channelID?.rawValue` | (interpolation in `NativeChannelManagementIntent.path`, slice 21 row `\(channelID`) | `K60ChannelManagementContractTests.testEditIsPatchOnChannelPathWithOnlyChangedKeysAndAuditReason` | pinned |
| `/api/channels/{}/permissions/{}/\(parts[index` | (final-forward interpolation, slice 21 row `\(parts`) | `K60ChannelManagementContractTests.testPermissionOverwritePutAndDeleteUseTargetPathAndBothCASVersions` | pinned |
| `/api/city/nodes/{}` | GET (no query, no body) | `K60RoamNodeWalkingContractTests.testNodeDetailIsBareGetOnNodePathAndDecodesTheChallengeCard`, `testNodeDetailForAnotherNodeOrOfflineNodeIsNotShown` | pinned (MP `poi-challenge _load`: poiId, name, description, lat/lng, radiusM, nodeLevel, tags, status, merchantId/Name/Address, templateTitle, validationMethod, completed, favorited, canInteract, needRedeem, couponId, photoRequired 0/1, questionName (?→？), questionA–D, badgeCode, photoRequireDesc, quotesJson, photoCredit, averageRating/ratingCount; other poiId → malformed; 410 → nodeUnavailable; 节点不存在 → nodeNotFound) |
| `/api/city/nodes/complete` | POST multipart on `api/city/nodes/{id}/complete`: `lat, lng` (GCJ-02 fix), `answer, photoUrl, code` | `K60RoamNodeWalkingContractTests.testCompleteNodeIsMultipartPostWithGCJFixAnswerPhotoCodeAndDecodesRedeemReceipt`, `testCompleteNodeRejectionCarriesServerReasonAndForeignReceiptIsMalformed` | pinned (needRedeem required, alreadyClaimed, poiId; code 500 + msg → `rejected(msg)`; foreign poiId → malformed) |
| `/api/city/nodes/merchant/{}` | GET (no query) | `K60RoamNodeWalkingContractTests.testMerchantNodeIsBareGetOnMerchantPathAndDecodesPoiNameFavorited`, `testMerchantNodeWithoutPoiHidesTheBlockAndBadIDSendsNothing` | pinned (`merchant-node-favorite.js` shapeMerchantNode: poiId, name, favorited; null hides the block) |
| `/api/city/walking/target` | GET `poi_id` only | `K60RoamNodeWalkingContractTests.testWalkingTargetIsGetWithPoiIDOnlyAndDecodesWGS84Lease`, `testWalkingTargetForAnotherNodeOrGCJDatumIsRejectedAndOtherKindsSendNothing` | pinned (schemaVersion 1, kind cityNode, id, title, longitude/latitude, datum wgs84, region, authorityRevision `city:{id}:…`, issuedAtMs/expiresAtMs ≤ 300 s → monotonic deadline; non-city kinds send nothing) |
| `/api/circle-theme/instance/{}/offers` | GET (no query) | `K60CircleThemeOfferCardContractTests.testOffersIsBareGetOnTopicPathAndKeepsEveryOfferRow`, `testOffersThatAreNotObjectRowsAreMalformedAndBadTopicSendsNothing` | pinned (MP `play/circle`: offerId, candidateCode, candidateName, supplyName, completed; non-object row → malformed; reads capability required) |
| `/api/circle-theme/session/{}/card` | GET (no query) | `K60CircleThemeOfferCardContractTests.testCardIsBareGetOnSessionPathAndDecodesThemeRecordsAnswersAndMemoryLines`, `testCardForAnotherSessionIsMalformedAndUnsafeSessionIDSendsNothing` | pinned (id/sessionId, themeCode upper-cased, status, recordedMerchantCount → stages, records, answers, memoryLines) |
| `/api/city-game/acquisition/titles` | GET `regionId` only | `K60CityAcquisitionQuoteContractTests.testTitlesIsGetWithRegionIDOnlyAndDecodesPersonalTitleLedger`, `testTitlesForAnotherMemberOrInconsistentPointsIsRejected` | pinned (titleId, pointId, ownerTeamId, status, acquiredAt, titleRetained, transferAllowed, serviceFeesAvailable, pointsBefore/After, pointCost, actionsBefore/After, termSeconds, requestId, quoteId; other member or before−after ≠ cost → rejected) |
| `/api/city-game/acquisition/command` | POST JSON QUOTE `requestId, kind, regionId, instanceId`; CONFIRM `requestId, kind, regionId, quoteId, quoteHash, confirmed` | `K60CityAcquisitionQuoteContractTests.testQuoteCommandIsPostJSONWithRequestKindRegionInstanceOnly`, `testConfirmCommandCarriesQuoteIDHashAndConfirmedAndNeedsWriteApproval` | pinned (points only; a read-only approval sends nothing) |
| `/api/city-game/acquisition` | (prefix of state/titles/quote/command/request) | `K60CityAcquisitionQuoteContractTests` (all) | pinned |
| `/api/city-game/game/action/{}` | GET (no query, no body) | `K60CityGameLoopContractTests.testGameActionReceiptIsBareGetOnRequestIDPathAndDecodesTheOriginalOutcome` | pinned (requestId, decision, currentVersion, diceFace, pointsCharged; validated against the original intent) |
| `/api/city-game/action-budget` | (prefix of `/state`, `/request/{}`) | `K60CityParticipationBudgetContractTests.testActionBudgetStateIsGetWithRegionOnlyAndDecodesUnitsRulesAndDice` | pinned |
| `/api/city-game/team-participation` | (prefix of `/state`, `/invite`, `/command`, `/request/{}`) | `K60CityParticipationBudgetContractTests.testParticipationStateIsGetWithRegionOnlyAndDecodesBindingTeamAndSession` | pinned |
| `/api/city-game/arrival-evidence` | (prefix of `/state`, `/request/{}`, `/evidence/{}`) | `K60CityTaskEvidenceContractTests.testArrivalStateIsGetWithRegionOnlyAndDecodesIssuablePoint` | pinned |
| `/api/city-game/neutral-tasks` | (prefix of `/state`, `/request/{}`) | `K60CityTaskEvidenceContractTests.testNeutralStateIsGetWithRegionOnlyAndDecodesBindingAndTasks` | pinned |
| `/api/city-game/onsite-tasks` | (prefix of `/state`, `/request/{}`, `/result/{}`) | `K60CityTaskEvidenceContractTests.testOnsiteStateIsGetWithRegionOnlyAndDecodesEvidenceBoundTask` | pinned |
| `/api/city-game/territory/property` | (prefix of `/{propertyId}`) | `K60CityHistoryFairnessContractTests.testTerritoryPropertyIsGetOnIDPathAndDecodesPropertyCard` | pinned |
| `/api/v1/community/feeds` | (prefix of `/feeds/{mode}`) | `K60CommunityFeedContractTests.testFeedIsGetOnModeWithLimitCursorScoreAndCityAndDecodesPostCard` | pinned |
| `/api/v1/community/me/{}` | (`me/posts`, `me/bookmarks`, `me/enforcements`) | `K60CommunityFeedContractTests.testMyPostsIsGetWithLimitAndCursorAndRequiresBooleanHasMore`, `K60CommunityGovernanceContractTests.testEnforcementsIsGetWithLimitThirtyAndCursorAndDecodesTypeRuleStatusAppeal` | pinned |
| `/api/city/nodes/{}/complete` | same route as `/api/city/nodes/complete` (mutation descriptor `RoamExperienceMutation.completeNode`) | `K60RoamNodeWalkingContractTests.testCompleteNodeIsMultipartPostWithGCJFixAnswerPhotoCodeAndDecodesRedeemReceipt` | pinned |

Slice notes:
- Real Core senders only: `NativeChannelModerationFlow`, `NativeChannelReportFlow`, `RoamService`, `PlayerGapService`, `CityWalkingAuthorityReader`, `PlayExperienceService`, `CityAcquisitionService` behind `CityAcquisitionTransport`, `CityGameHTTPService`. No Core model change: every field the poi-challenge card, merchant node block, circle page and acquisition sheet show is decoded.
- No money route in this slice (acquisition spends game points; the command is request shape plus the write-approval gate; no switch changed).
- `swiftc` was not run; every Core symbol was grepped for its signature (`APIConfiguration` throws, `WalkingTargetReference.init` throws, `RoamDeviceFix.init` throws, `NativeChannelManagementScope`/`Approval`/`HTTPService` throw, `PlayExperienceSession.init` throws, `circleOffers`/`circleCard`/`titles`/`submit`/`receipt(for:)` async throws, `merchantCityNode` async non-throwing). No `await` inside an assertion, no `hash`/`description`/`name` test properties, no `"#` inside a raw string, new type names only (`K60GovernanceReceipt*`, `K60NodeWalk*`, `K60CircleOffer*`).

## Slice 23 (11-30): publishing create-requests + AI quota, shop NPC chat, welcome-note receipt, coupon pass, upload receipt; money request shapes: cart, coop deposit, club personal receiver + settlement — 25 paths

| path | method | test | status |
|---|---|---|---|
| `/api/activity/create-requests/submit` | POST JSON `protocolVersion, requestId, payloadSHA256, payloadBase64Chunks` (chunks decode to `name, addressName, imgUrl, templateId, categoryIds, tickets`) | `K60ActivityCreateRequestContractTests.testSubmitPostsOriginalCreateEnvelopeAndDecodesCommittedReceipt`, `testSubmitIsNotSentWithoutWriteApproval` | pinned (outcome `.acknowledged`; state, committed, activityID from `originalResult.activityId`, msg, auditState, processing.spotCheckState; `api/activity/publish` never sent) |
| `/api/activity/create-requests/read` | POST JSON `protocolVersion, requestId, payloadSHA256` | `K60ActivityCreateRequestContractTests.testReadPostsRetainedIdentityAndDecodesReceiptWithProcessing` | pinned (state, terminal, activityID, auditState/Actions, postProcessing, processing.requestID/spotCheckState/canResume, audits[], media[].state/traceSHA256/risky) |
| `/api/activity/create-requests/resume-post-processing` | POST JSON `protocolVersion, requestId, payloadSHA256` | `K60ActivityCreateRequestContractTests.testResumePostsRetainedIdentityAndDecodesUpdatedProcessing`, `testResumeIsNotSentWithoutResumableCommittedReceipt` | pinned (committed, activityID, processing.spotCheckState/canResume, audits[].association) |
| `/api/ai/theme/draft/quota` | POST, no body / no query | `K60ActivityCreateRequestContractTests.testAIQuotaIsBodylessPostAndDecodesLimitedCounts`, `testAIQuotaDecodesExhaustedAndUnlimitedShapes` | pinned (`PublishingAIQuota` limited, remaining, limit, exhausted; unlimited/null shape) |
| `/api/ai/npc/shop-chat` | POST JSON `requestId, nodeId, message` (exact key set) | `K60ShopNPCChatContractTests.testShopChatIsJSONPostWithRequestIDNodeIDMessageAndDecodesReplyRelationEffects`, `testRejectedReplyKeepsRetryAfterErrorCodeAndNotRunSafetyDecision`, `testClosedProductionGateAndTextOnlyGrantsSendNothing` | pinned (outcome, safetyDecision, retryable, safeText, relation name/state/value/line, effects key/delta/label, retryAfterSeconds, errorCode) |
| `/api/ai/npc/voice-chat` | POST multipart `file` (audio/mp4), `nodeId, requestId` | `K60ShopNPCChatContractTests.testVoiceChatIsMultipartPostWithFileNodeIDRequestIDAndDecodesASRAndReply` | pinned (asr, safeText, outcome) |
| `/api/common/uploadOSS/receipt` | GET (route grant only) | `K60UploadReceiptContractTests.testRuntimeRouteGrantIsExactGetUploadOSSReceipt`, `testImageUploadRecoverySendsNoReceiptReadEvenWithAllGatesOpen` | pinned as not sent: no native sender (`IMExpandedService.recoverImageUpload` throws `.notConfigured`, dropped per mp-states receipt); grant accepts only GET |
| `/api/club/open-settings/welcome-note-receipt` | POST JSON `clubId, requestId, sourceSHA256` | `K60ClubWelcomeNoteContractTests.testWelcomeNoteReceiptIsJSONPostWithRequestIdentityAndDecodesAppliedNote`, `testWelcomeNoteReceiptDecodesRejectedMessage`, `testWithoutReceiptApprovalNoReceiptReadIsSent` | pinned (protocolVersion, actorMemberId, clubId, state APPLIED/REJECTED, welcomeNote, message, auditId, recordedAt) |
| `/api/coupon/qr-token` | POST multipart `couponHistoryId` | `K60CouponPassContractTests.testQRTokenIsFormPostWithCouponHistoryIDAndDecodesPassFields`, `testQRTokenTerminalUsedReceiptNeedsNoCredential`, `testDisabledServiceSendsNothing` | pinned (useStatus, expiresIn/Text, token, qrcodeUrl, couponName, description, startTime, endTime) |
| `/api/coupon/status` | POST multipart `couponHistoryId` | `K60CouponPassContractTests.testStatusIsFormPostWithCouponHistoryIDAndDecodesUseStatusAndUseTime`, `testOrderLifecycleCouponStatusUsesSameContract`, `testNotMineMessageMapsToNotMine` | pinned (useStatus, useTime, stateKey; "无权查看该券" → `.notMine`) |
| `/api/club/event-ops/waitlist/{}` | template of `status`/`join`/`cancel` | `K60ClubEventOpsContractTests` (slice 17 rows) | pinned (concrete routes) |
| `/api/v1/community/posts/{}/actions/{}` | template of `actions/LIKE`, `actions/BOOKMARK` | `K60CommunityActionContractTests` (slice 18 rows) | pinned (concrete routes) |
| `/api/club/personal-receiver/bind` | POST `clubId, jsCode, consent` (`consent: true`, jsCode trimmed) | `K60ClubSettlementReceiverContractTests.testReceiverBindContract`, `testBindAndUnbindSendNothingWhileGateClosed` | pinned (request shape only, money kind `.payout`; nothing sent and `.closed` while the gate is closed) |
| `/api/club/personal-receiver/status` | GET `clubId` | `K60ClubSettlementReceiverContractTests.testReceiverStatusContract`, `testReceiverStatusPausedShowsRebind` | pinned (pageState, payoutPending, paused, canUnbind, bindKey, stateKey, tone; paused → rebind) |
| `/api/club/personal-receiver/unbind` | POST `clubId` | `K60ClubSettlementReceiverContractTests.testReceiverUnbindContract` | pinned (request shape only, `.payout`; not sent while gate closed) |
| `/api/club/settlement/mine` | POST `{}` | `K60ClubSettlementReceiverContractTests.testSettlementMineContract` | pinned (`PayoutSettlementClub` id from numeric or string clubId, name; nameless row → `.malformed`) |
| `/api/club/settlement/withdraw` | POST (never sent) | `K60ClubSettlementReceiverContractTests.testSettlementWithdrawIsNeverSent` | not pinnable: no Core sender, MP settlement page doesn't call it; test pins transport refusal `.notConfigured`, `.payout` class, forced off as bank-withdrawal, refused on China production |
| `/api/cart/add` | — | `K60CartContractTests.testLegacySingleSegmentCartAddHasNoNativeSender` | not pinnable: no Core sender (money-switch list only); native add is `api/cart/cart/add` |
| `/api/cart/cart/add` | POST multipart `product_id, sku_id, quantity, is_buy` (`is_buy=0`) | `K60CartContractTests.testCartAddIsMultipartPostWithProductSkuQuantityAndIsBuyZero` | pinned (request shape; nil order reference for non-redeem) |
| `/api/cart/update` | POST multipart `cart_id, sku_id, quantity` | `K60CartContractTests.testCartUpdateIsMultipartPostWithCartSkuAndQuantity` | pinned (request shape) |
| `/api/cart/delete` | POST multipart `cartids` | `K60CartContractTests.testCartDeleteIsMultipartPostWithCartIDs`, `testCartDeleteWithoutApprovalSendsNothing` | pinned (request shape; nothing sent when gate closed) |
| `/api/cart/order/settlement` | POST multipart `cartids, remark, addressid` | `K60CartContractTests.testOrderSettlementIsMultipartPostWithCartIDsRemarkAddressAndDecodesOrderReference` | pinned (request shape; `data:"9031"` → order reference 9031) |
| `/api/coop/deposit/create` | — | — | not pinnable: no native sender (MP `pages/coop/list` + money switch only) |
| `/api/coop/deposit/create/app` | POST form `inviteId` (`MerchantGapOperationsClient`); POST JSON `id` (`MerchantRound4Client`) | `K60CoopDepositContractTests.testDepositCreateAppFromInviteIsFormPostWithInviteID`, `testDepositCreateAppFromCoopIsJSONPostWithID`, `testDepositCreateClosedGatesSendNothing` | pinned (request shape; merchant-side). **Two Core senders disagree on body (form `inviteId` vs JSON `id`)** — both pinned as-is, needs backend/merchant owner decision |
| `/api/coop/deposit/refund/retry` | POST form `inviteId` | `K60CoopDepositContractTests.testDepositRefundRetryIsFormPostWithInviteIDAndReceiptKeepsServerMessage`, `testDepositRefundRetryClosedGateSendsNothing` | pinned (request shape; merchant-side; refund receipt keeps server `msg`) |

Slice notes:
- Real Core senders: `PublishingService` (create-requests, quota), `ShopNPCHTTPClient` via `ShopNPCAuthenticatedHTTPTransport`, `ClubWelcomeNoteService`, `CouponCodeHTTPService` + `OrderLifecycleService`, `WalletCommerceDormantAdapter`, `MerchantGapOperationsClient` / `MerchantRound4Client`, `PayoutReceiverService`. Gates are opened only by each test's own approval / `payoutEnabled` / `allowsMoneyWrite` arguments; no switch changed, `ReleaseMoneyWriteSwitch` untouched. No Core model change.
- Not pinnable (no Core sender): `api/cart/add`, `api/coop/deposit/create`, `api/club/settlement/withdraw`, `api/common/uploadOSS/receipt` — each has a test proving it is never sent.
- **Open finding for the merchant owner:** `api/coop/deposit/create/app` has two Core senders with different bodies (form `inviteId` vs JSON `id`); both pinned as they are.
- `swiftc` not run; files scanned for the 03:10 / 12:40 traps (no `await` in assertions, no `hash`/`name`/`description` properties, no `"#` in `#"…"#`, unique type names in `Tests/`).

## Slice 24 (11-30): external-game paid orders, merchant safety summary, coop contact + display terms, settlement note; rows for paths pinned earlier under another test — 10 paths

| path | method | test | status |
|---|---|---|---|
| `/api/external-game/orders` | POST JSON `gameId, provider, requestId` (exact key set; `requestId` = `ego-` + entropy, caller id kept) | `K60ExternalGameOrderContractTests.testPurchaseIsJSONPostWithGameProviderRequestIDAndDecodesOrderFact`, `testPurchaseKeepsCallerRequestIDAndProviderAndDefaultsMissingSplitFields`, `testPurchaseSendsNothingWhilePaymentSwitchIsOffAndRejectedOrderIsNil` | pinned (money: request shape only; payment switch opened only through `testDerivation` inside the test and restored; orderNo, gameId, amountFen, creatorShareBps, channelFeeBearer/Fen, creatorNetFen, platformShareFen, provider, state, licenseStatus + defaults) |
| `/api/external-game/orders/{orderNo}` | GET (path helper only) | `K60ExternalGameOrderContractTests.testOrderDetailAndConfirmTestHavePathsButAreNeverSent` | not pinnable: no Core sender (`ExternalGameReviewPaths.orderDetail` unused); test pins the path and that it is not a money kind |
| `/api/external-game/orders/{orderNo}/confirm-test` | POST (path helper only) | same test | not pinnable: no Core sender; pins grant key `/api/external-game/orders/{}/confirm-test`, money kind `.payment`, and that a purchase never sends it |
| `/api/community-trust/safety/merchants/{merchantId}` | GET (no query, no body) | `K60CommunityTrustContractTests.testMerchantSafetyIsGetOnMerchantIDPathAndDecodesSummaryNote`, `testMerchantSafetyWithoutWindowDropsScopeDaysAndInsufficientSampleShowsNothing`, `testMerchantSafetyWithoutPositiveIDSendsNothingAndFailureShowsNothing` | pinned (MP `subpackageMember/components/cy/profile/merchant-safety-summary` `shapeMerchantSafety`: sampleStatus SUFFICIENT only, level → text, sampleCount (string tolerated), windowDays → note; insufficient/unknown/failure → hidden; id ≤ 0 sends nothing) |
| `/api/coop/contact` | POST JSON `id` (exact key set) | `K60CoopContactTermsContractTests.testCoopContactIsJSONPostWithInviteIDOnlyAndDecodesConversationID`, `testCoopContactRefusalKeepsServerSentenceAndOffersRetry`, `testCoopContactWithoutTokenSendsNothing` | pinned (`PlayerContentRound4Service.contactHost`; MP `pages/coop/invite-detail` `contactPartner`; conversationId, peerMemberId; 403 keeps msg) |
| `/api/coop/offer/display-terms` | GET `offerId`; POST JSON `offerId, included, extraSpendText, reserveRequired, dailyCapacity, validStart, soldOutRuleText, storefrontImg` | `K60CoopContactTermsContractTests.testDisplayTermsReadIsGetWithOfferIDOnly`, `testDisplayTermsWriteIsJSONPostWithPageKeysAndNullDailyCapacity`, `testDisplayTermsWriteKeepsDailyCapacityNumber` | pinned (request builder `PlayerContentMPContract` only; MP `pages/topic/merchantinfo`; no live sender, nothing to decode) |
| `/api/fe/reference-settlement/note` | GET `chapterId` | `K60CoopContactTermsContractTests.testReferenceSettlementNoteIsGetWithChapterIDOnly` | pinned (request builder only; MP `chapter-node-form`; no live sender) |
| `/api/city-game/state/snapshot` | GET `regionId, boardId, seasonId, rulesReleaseId, revision, south, west, north, east, datum, zoom, layers, limit, sync` | `K60CityHistoryFairnessContractTests.testOrderedMapDeltasIsGetWithOriginalScopeAndCursorAndDecodesReplacedPoint` (slice 15) | pinned earlier (opening request of `CityOrderedMapReader`; row was missing) |
| `/api/ai/theme/draft` | — | `QuickPublishSimplePageTests` (never requested) | not pinnable: catalog constant `unusedThemeDraftPath`, no sender; generation goes through `ai/theme/draft/prepare` + `execute` (slice rows above) |
| `/api/coop/offer/circle-supply/reconfirm` | — | — | not pinnable: route-catalog string only; the Core sender (`CooperationFlowContracts`) uses `reconfirm-current`, which is merchant-side → merchant slice |

Slice notes:
- Real Core senders: `ExternalGameReviewClient.purchaseGame`, `CommunityTrustPlayerService.merchantSafety`, `PlayerContentRound4Service.contactHost`; `PlayerContentMPContract` builders for the two routes that have no sender yet. No Core model change: `CommunityTrustPlayerService.safetySummary` already matches the MP `shapeMerchantSafety`.
- Money: `ReleaseMoneyWriteSwitch` untouched; only `testDerivation` is set inside a test and restored with `defer`.
- `swiftc` not run; files checked for the 03:10 / 12:40 traps (no `await` inside assertions, no `hash`/`name`/`description` properties, every throwing helper called with `try`, no `"#` inside `#"…"#`, type names unique in `Tests/`).

## Next slices (not done yet)

After slice 24 a recount (concrete Core literals with no row in any `k60-contracts*` receipt) still finds non-merchant player/creator writes behind heavy session harnesses: `api/activity/update` (`ActivityEditingService`), `api/activity/publish` (club `PublishModesService`), `api/club/join` (`RePoint06ClubJoin`), `api/creator/apply` (`CreatorApplicationCoordinator`), `api/fund/preflight/bank-withdrawal` (money, shape only), `api/coop/invite`, `api/club/merchants`. Then the merchant routes (`deferred-merchant`): `api/city-game/merchant/operations*`, `api/club-direct-merchant/{club,merchant}`, `api/coop/{candidates/*,handle,offer/*,perk-template/*,perks/attach,pool/*,review/save}`, `api/coupon/{command-receipt,mypublishlist,publish,stop,verification}`, `api/fe/reference-settlement/{merchant,merchant/export,note,payer/export}`, `api/free-explore/bundle/merchant/*`. Next run: merchant slice, request shape only.
