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

## Not done yet (next runs)

- **Have a Core sender, existing tests but no literal pin:** `api/topic/cover/selection`, `api/topic/cover/selection/status` (`OwnedTopicCoverClient`), `api/workshop/owned/package`, `api/workshop/v2/purchased/installed-text/detail`, `api/workshop/purchased/professional-operations/{submit,status,cancel,history}`, `api/workshop/purchased/professional-targets/{list,detail}`, `api/play/city-orientation/answer`, `api/video-bounty/accrual` (offline queue catalog), `api/reward-pledge/fulfilment/{preview,redeem,awards,resolve}`, `api/reward-pledge/ops/{op}/{key}`.
- **Catalog only (no Core sender found):** `api/play/achievements`, `api/play/check/{bargain,momentum,rest}`, `api/play/journey/call`, `api/play/route-action`, `api/support/tickets{,/list,/detail}`, `api/topic/cover`, `api/topic/edit-requests/resume-post-processing`, `api/workshop/creator/{pending-packages,public-theme-use}`, `api/workshop/owned/{list,detail}`, `api/workshop/purchased/{list,detail,install,installed-text/detail,professional-operations,professional-targets}`, `api/registration/scan_qr_code{,_chapter}` (merchant redemption: deferred-merchant).
- **Already literal-pinned by older Core tests, not yet in a K60 receipt:** the remaining ~420 p–z literals (play, topic, roam, team, template, registration, platform-pass, video-bounty, verify, pay, wallet, withdrawal…). They are re-checked domain by domain after the untested list is empty.
