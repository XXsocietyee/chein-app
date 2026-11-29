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

## Next slices (not done yet)

Lane slice a–f only. Still open (concrete, non-merchant): `api/activity/*` writes (`create-requests/{submit,read,resume-post-processing}`, `update` via `ActivityEditingService` with grants, `delete`, `publish`, `publish_precheck`, `update_publish_status`), `api/agreement/get`, `api/ai/*` (npc chat/profile/event, safety precheck, template fill, theme draft/*), `api/analytics/events/batch`, `api/approved-topic-release/v1/*`, `api/asset/withdraw`, `api/audit/*`, `api/author-write/receipt`, `api/badge/wall-v2`, `api/balance/list`, `api/cart*`, `api/category/list`, `api/channel/redeem*`, `api/circle-theme/*`, `api/city/nodes*`, `api/city/walking/target`, `api/club/*` (remaining: access/me, badge/*, crm, event-notification, event-ops, governance, join, quit, post/*, roles/*, settlement/*, topic-setting, open-settings, personal-receiver…), `api/club-compensation/editions|hours`, `api/comment/*`, `api/common/*`, `api/community-trust/*`, `api/compliance/*`, `api/content-draft/*` (no sender), `api/content-landing/*`, `api/coop/*`, `api/coupon/*` (remaining), `api/creativesquare/*` (info, action, like, bookmark, report, delete), `api/device/push-token`, `api/external-game/orders*` (money), `api/external-game/submissions*` detail, `api/fe/reference-settlement/*`, `api/free-explore/bundle/*`, `api/fund/preflight*`, `api/city-game/*`, `api/channel-platform/*`, `api/channels/*`, `api/friend/*` (remaining: accept, cancel, remark, remove, request, channel-invite/*, team-invite/*, directory), `api/v1/community/*`. Then templated (`{}`) paths. Merchant paths last (`deferred-merchant`).
