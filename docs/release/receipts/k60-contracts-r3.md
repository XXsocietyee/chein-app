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

## Next slices (not done yet)

Remaining concrete non-merchant paths with no literal test: the `api/im/*` family (~27), `api/native/home/return/*` and `api/native/device|blacklist/*` (~11), `api/club/calendar/sessions`, `api/club/chat`, `api/club/lead/start|settle`, `api/workshop/*purchased*` and `creator/*`, `api/rewards/noncash/*`, `api/official/*`, `api/v1/community/*`, `api/topic/cover/*`, `api/team/pool*`, `api/support/tickets*`, `api/play/*` (check, egg, companionLine, journey/call, orient/session, achievements), `api/member/*`, `api/cart*`, `api/invite/revoke`, `api/user/follow`, and the rest of the 132. After those come templated (`{}`) paths: channels, channel board/progress, creator maintenance, and fund preflight. Merchant paths are last (`deferred-merchant`).
