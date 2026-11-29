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

## Next slices (not done yet)

Concrete non-merchant g–o paths still without a literal test: the rest of `api/im/*` (chain, channel check-in, file/voice/video receipt/policy/upload, message context/mutations/recall/request/search/pins, moderation ban/kick, notify-log, unread-summary, device/attempts), `api/game/session`, `api/host-tip/intent`, `api/invoice`, `api/live-activity/token`, `api/location-share/personal*`, `api/login/wechat/app`, `api/marketing/*`, `api/mod-*`, `api/official/*`, `api/onboarding/get`, `api/orient/*`. After those: the templated (`{}` / interpolated) `api/guilds/*`, `api/im/*`, `api/media/asset/*`, `api/official/*` paths. Merchant (`api/merchant/*`) last, `deferred-merchant`.
