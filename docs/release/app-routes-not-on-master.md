# App routes that chengyin master does not serve

For the backend lead. Generated from source on the release route review 12-22; no server was called.

- Server side: chengyin `origin/master` **`ebff74be80efde11523f51e900a09b373ed8b0a8`**, exported with `tools/export_server_routes.py` into `Tests/ContractChecks/server-routes-master.json`.
- App side: every Swift string literal in `App/`, `Core/` and `CheinUI/Sources/` that is an API path, with interpolation counted as one segment. Literals that end in `/` are prefixes, not routes. The literal has no HTTP method, so a path counts as served when master maps it with any method.
- `Tests/ContractChecks/check_release_routes.py` counts these literals: 547 in total, including 61 that only appear in route tables. The number may only go down.

## How to read the columns
- **Release**: yes when at least one calling file is compiled into a Release build, meaning it is outside `#if DEBUG` and not in the Release `EXCLUDED_SOURCE_FILE_NAMES`. It says the code can run in Release, not that a screen is wired to it.
- **User sees**: from the app's own route table (`ChinaReviewedRouteCapability`).
  - "refused before sending (marked missing)": a `.missing` row or `backendAbsentGrantPaths` row, so the app refuses the call before sending.
  - "refused by the production wire guard (no grant)": not marked missing, but no grant in `ChinaReviewedRouteCapability` names it. `refuseUnwiredChinaProduction` stops it with `notConfigured`.
  - "**may be sent**": a grant names the route, so on the production host the call can go out and master answers 404. These are the routes to look at first. Feature switches ahead of the grant may still hide the screen.
- **Player**: ★ marks a route whose Release caller is not merchant, creator, admin, payment or diagnostics code, so it is likely on a page a normal player reaches. This is a heuristic from the feature family and the calling file name; please confirm per screen.
- **Callers**: at most 3 files are listed.

486 routes with a caller: 485 can run in Release, 394 are marked ★, 19 are **may be sent**.

The callers are often audit, allow-list or contract files rather than screens, and those do not count towards ★.


## AI creation (2)

| route | player | Release | user sees | callers |
|---|---|---|---|---|
| `/api/ai/npc` |  | no | nothing (DEBUG-only or left out of Release) | `App/DesignFixtures/CurFixtures2.swift` |
| `/api/npc/chat/delete` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `App/RegionalEndpointAllowlistSectionView.swift`, `Core/NPCChatAndSceneAISafetyAudit.swift`, `Core/RegionalEndpointAllowlistAudit.swift` |

## Account and profile (6)

| route | player | Release | user sees | callers |
|---|---|---|---|---|
| `/api/member/attributes` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityGameHTTPService.swift`, `Core/CityMonopolyService.swift` |
| `/api/member/attributes/ledger` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityGameHTTPService.swift`, `Core/CityMonopolyService.swift` |
| `/api/member/titles/equip` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityGameHTTPService.swift`, `Core/CityMonopolyService.swift` |
| `/api/user/deregister/result` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/DeregistrationStatusRules.swift` |
| `/api/user/follow-list` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/ProfileFollowListService.swift` |
| `/api/user/sms/send` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `App/RegionalEndpointAllowlistSectionView.swift`, `Core/RegionalEndpointAllowlistAudit.swift` |

## Account and sign-in (7)

| route | player | Release | user sees | callers |
|---|---|---|---|---|
| `/api/account/phone/link` | ★ | yes | **may be sent (in a production grant): master answers 404, page error state** | `Core/AccountPhoneLink.swift` |
| `/api/account/phone/link/confirm` | ★ | yes | **may be sent (in a production grant): master answers 404, page error state** | `Core/AccountPhoneLink.swift` |
| `/api/login/apple/nonce` | ★ | yes | **may be sent (in a production grant): master answers 404, page error state** | `Core/APIConfiguration.swift`, `Core/AccountComplianceContracts.swift` |
| `/api/login/password` | ★ | yes | nothing: called only while the server flag `passwordSignIn` is on (server branch `feature/password-sign-in-1222`) | `Core/APIConfiguration.swift` |
| `/api/user/login-password/status` | ★ | yes | nothing: called only while the server flag `passwordSignIn` is on (server branch `feature/password-sign-in-1222`) | `Core/PasswordSignIn.swift` |
| `/api/user/login-password/send-code` | ★ | yes | nothing: called only while the server flag `passwordSignIn` is on (server branch `feature/password-sign-in-1222`) | `Core/PasswordSignIn.swift` |
| `/api/user/login-password/set` | ★ | yes | nothing: called only while the server flag `passwordSignIn` is on (server branch `feature/password-sign-in-1222`) | `Core/PasswordSignIn.swift` |

## Account and sign-in (US) (3)

| route | player | Release | user sees | callers |
|---|---|---|---|---|
| `/api/us/auth/apple/challenges` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/USAppleService.swift` |
| `/api/us/auth/apple/exchange` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/USAppleService.swift` |
| `/api/us/auth/session` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/USAppleService.swift` |

## Activities and registration (4)

| route | player | Release | user sees | callers |
|---|---|---|---|---|
| `/api/activity/create-requests/read` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/ActivityCreateRequestContract.swift`, `Core/BusinessRuntimeConfiguration.swift`, `Core/PublishingTabRoutes.swift` |
| `/api/activity/create-requests/resume-post-processing` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/ActivityCreateRequestContract.swift`, `Core/BusinessRuntimeConfiguration.swift`, `Core/PublishingTabRoutes.swift` |
| `/api/activity/create-requests/submit` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/ActivityCreateRequestContract.swift`, `Core/BusinessRuntimeConfiguration.swift`, `Core/OfflineIdempotentWriteQueue.swift`, … |
| `/api/registration/original-event` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/OwnedOrderRead.swift`, `Core/ProfileOrderEventHost.swift`, `Core/ProfileService.swift` |

## App diagnostics (1)

| route | player | Release | user sees | callers |
|---|---|---|---|---|
| `/api/app/diagnostics` |  | yes | refused by the production wire guard (no grant): entry hidden or "not available" | `Core/MetricKitDiagnosticsUpload.swift` |

## Channels and IM (102)

| route | player | Release | user sees | callers |
|---|---|---|---|---|
| `/api/channel-platform/admission/requests/{}` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/BeGapImDesk.swift`, `App/ReviewedPlayerWriteLeases.swift` |
| `/api/channel-platform/governance/moderation/requests/{}` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `App/BeGapImDesk.swift` |
| `/api/channel-platform/governance/reports/requests/{}` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `App/BeGapImDesk.swift` |
| `/api/channel-platform/governance/requests/{}` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `App/BeGapImDesk.swift` |
| `/api/channel-platform/requests/{}` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `App/BeGapImDesk.swift` |
| `/api/channel/{}/board` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/BeGapImDesk.swift`, `Core/NativeChannelProgressFinalForward.swift`, `Core/NativeChannelProgressService.swift` |
| `/api/channel/{}/board/{}` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeChannelProgressService.swift` |
| `/api/channel/{}/board/{}/version` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `App/BeGapImDesk.swift` |
| `/api/channel/{}/progress/overview` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeChannelProgressFinalForward.swift`, `Core/NativeChannelProgressService.swift` |
| `/api/channel/{}/progress/privacy` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeProgressPrivacyContracts.swift` |
| `/api/channels` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `App/BeGapImDesk.swift` |
| `/api/channels/member-state-requests/{}` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/BusinessRuntimeConfiguration.swift`, `Core/NativeChannelPersonalStateFlow.swift` |
| `/api/channels/{}` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/ChannelDirectoryCatalogProducer.swift`, `Core/NativeChannelManagementFinalForward.swift`, … |
| `/api/channels/{}/archive` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeChannelManagementFinalForward.swift` |
| `/api/channels/{}/effective/{}` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeChannelManagementFinalForward.swift`, `Core/NativeChannelManagementService.swift` |
| `/api/channels/{}/members` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/NativeFriendChannelSourceFlow.swift` |
| `/api/channels/{}/op-log` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/AppSession.swift`, `Core/NativeChannelAuditFlow.swift` |
| `/api/channels/{}/permissions` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeChannelManagementFinalForward.swift`, `Core/NativeChannelManagementService.swift` |
| `/api/channels/{}/permissions/{}/{}` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeChannelManagementFinalForward.swift` |
| `/api/channels/{}/restore` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeChannelManagementFinalForward.swift` |
| `/api/guilds/{}/{}/channels` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/DesignFixtures/ChannelCloud1209Fixtures.swift`, `Core/NativeChannelManagementFinalForward.swift`, `Core/NativeChannelManagementIntent.swift`, … |
| `/api/guilds/{}/{}/channels/manage` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeChannelManagementService.swift` |
| `/api/im/appeals` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/BusinessRuntimeConfiguration.swift`, `Core/NativeChannelAppealFlow.swift`, … |
| `/api/im/appeals/{}/evidence` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/BeGapImDesk.swift`, `Core/NativeChannelAppealFlow.swift` |
| `/api/im/appeals/{}/withdraw` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/BeGapImDesk.swift`, `Core/NativeChannelAppealFlow.swift` |
| `/api/im/audit-log` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/AppSession.swift`, `App/BeGapImDesk.swift`, `App/ReviewedPlayerWriteLeases.swift`, … |
| `/api/im/chain/close` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/BusinessRuntimeConfiguration.swift` |
| `/api/im/chain/create` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/BusinessRuntimeConfiguration.swift` |
| `/api/im/chain/info` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/BeGapImDesk.swift`, `App/ReviewedPlayerWriteLeases.swift`, `Core/BusinessRuntimeConfiguration.swift`, … |
| `/api/im/chain/join` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/BusinessRuntimeConfiguration.swift` |
| `/api/im/chain/withdraw` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/BusinessRuntimeConfiguration.swift` |
| `/api/im/channel/checkin` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/BusinessRuntimeConfiguration.swift` |
| `/api/im/channel/checkin-rank` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/BusinessRuntimeConfiguration.swift` |
| `/api/im/channel/checkin-request` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/BusinessRuntimeConfiguration.swift` |
| `/api/im/channel/checkin-status` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/BeGapImDesk.swift`, `App/ReviewedPlayerWriteLeases.swift`, `Core/BusinessRuntimeConfiguration.swift` |
| `/api/im/device/attempts` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativePushAttemptRead.swift` |
| `/api/im/file/message/{}/authorization` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/BeGapImDesk.swift`, `Core/BusinessRuntimeRouteTemplate.swift`, `Core/IMFileService.swift` |
| `/api/im/file/message/{}/preview` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/BeGapImDesk.swift`, `Core/BusinessRuntimeRouteTemplate.swift`, `Core/IMFileService.swift` |
| `/api/im/file/receipt` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/BusinessRuntimeConfiguration.swift`, `Core/IMFileService.swift` |
| `/api/im/file/scan` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/BusinessRuntimeConfiguration.swift`, `Core/IMFileService.swift` |
| `/api/im/file/upload` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/BusinessRuntimeConfiguration.swift`, `Core/IMFileService.swift` |
| `/api/im/ingame/resolve` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/BusinessRuntimeConfiguration.swift`, `Core/InGameChannels.swift` |
| `/api/im/ingame/summary` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/BusinessRuntimeConfiguration.swift`, `Core/InGameChannels.swift` |
| `/api/im/interaction/request` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/BusinessRuntimeConfiguration.swift`, `Core/NativeChannelChain.swift` |
| `/api/im/members/{}/roles` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeChannelRoleFlow.swift` |
| `/api/im/message` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeChannelMessageFinalForward.swift` |
| `/api/im/message/context` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeChannelMessageFinalForward.swift`, `Core/NativeChannelMessageService.swift` |
| `/api/im/message/edit` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/NativeChannelMessageEntry.swift`, `Core/NativeChannelMessageFinalForward.swift`, `Core/NativeChannelMessageService.swift` |
| `/api/im/message/mutations` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeChannelMessageFinalForward.swift`, `Core/NativeChannelMessageService.swift` |
| `/api/im/message/recall` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/NativeChannelMessageEntry.swift`, `Core/NativeChannelMessageFinalForward.swift`, `Core/NativeChannelMessageService.swift` |
| `/api/im/message/request` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeChannelMessageFinalForward.swift`, `Core/NativeChannelMessageService.swift` |
| `/api/im/message/{}/attachment` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/BeGapImDesk.swift`, `App/NativeChannelAttachmentPreviewAssembly.swift`, `Core/NativeChannelAttachmentDescriptorTransport.swift`, … |
| `/api/im/message/{}/revisions` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeChannelMessageFinalForward.swift`, `Core/NativeChannelMessageService.swift` |
| `/api/im/moderation/actions` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/BeGapImDesk.swift`, `App/ReviewedPlayerWriteLeases.swift`, `Core/BusinessRuntimeConfiguration.swift`, … |
| `/api/im/moderation/ban` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/BusinessRuntimeConfiguration.swift` |
| `/api/im/moderation/kick` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/BusinessRuntimeConfiguration.swift` |
| `/api/im/moderation/me` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/BusinessRuntimeConfiguration.swift`, `Core/NativeChannelAppealFlow.swift`, … |
| `/api/im/moderation/timeout` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/BusinessRuntimeConfiguration.swift` |
| `/api/im/moderation/{}/revoke` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeChannelModerationFlow.swift` |
| `/api/im/mute-receipt` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/BusinessRuntimeConfiguration.swift`, `Core/IMExpandedService.swift` |
| `/api/im/mute-state` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/BusinessRuntimeConfiguration.swift`, `Core/IMExpandedService.swift` |
| `/api/im/notification-requests/{}` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `App/BeGapImDesk.swift` |
| `/api/im/notify-log` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeChannelNotificationFinalForward.swift`, `Core/NativeChannelNotificationService.swift` |
| `/api/im/notify-pref` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/NativeChannelNotificationEntry.swift`, `Core/NativeChannelNotificationFinalForward.swift`, `Core/NativeChannelNotificationService.swift` |
| `/api/im/pin` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/NativeChannelMessageEntry.swift`, `Core/NativeChannelMessageFinalForward.swift`, `Core/NativeChannelMessageService.swift` |
| `/api/im/pins` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/NativeChannelMessageEntry.swift`, `Core/NativeChannelMessageFinalForward.swift`, `Core/NativeChannelMessageService.swift` |
| `/api/im/pins/sort` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/NativeChannelMessageEntry.swift`, `Core/NativeChannelMessageFinalForward.swift`, `Core/NativeChannelMessageService.swift` |
| `/api/im/poll/create-receipt` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/BusinessRuntimeConfiguration.swift`, `Core/GroupPollCoordinator.swift`, `Core/GroupPollService.swift` |
| `/api/im/read-receipt` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/BusinessRuntimeConfiguration.swift`, `Core/IMExpandedService.swift` |
| `/api/im/read-state` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/BusinessRuntimeConfiguration.swift`, `Core/IMExpandedService.swift` |
| `/api/im/roles` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/BeGapImDesk.swift`, `App/ReviewedPlayerWriteLeases.swift`, `Core/BusinessRuntimeConfiguration.swift`, … |
| `/api/im/roles/{}/members` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeChannelRoleFlow.swift` |
| `/api/im/route-share-source` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/BusinessRuntimeConfiguration.swift`, `Core/IMExpandedService.swift` |
| `/api/im/search` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/NativeChannelMessageEntry.swift`, `Core/NativeChannelMessageFinalForward.swift`, `Core/NativeChannelMessageService.swift` |
| `/api/im/unpin` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/NativeChannelMessageEntry.swift`, `Core/NativeChannelMessageFinalForward.swift`, `Core/NativeChannelMessageService.swift` |
| `/api/im/unread-summary` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeChannelNotificationFinalForward.swift`, `Core/NativeChannelNotificationService.swift` |
| `/api/im/video/message/{}/authorization` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/BeGapImDesk.swift`, `Core/BusinessRuntimeRouteTemplate.swift`, `Core/IMVideoService.swift` |
| `/api/im/video/message/{}/preview` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/BeGapImDesk.swift`, `Core/BusinessRuntimeRouteTemplate.swift`, `Core/IMVideoService.swift` |
| `/api/im/video/policy` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/BusinessRuntimeConfiguration.swift`, `Core/IMVideoService.swift` |
| `/api/im/video/receipt` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/BusinessRuntimeConfiguration.swift`, `Core/IMVideoService.swift` |
| `/api/im/video/upload` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/BusinessRuntimeConfiguration.swift`, `Core/IMVideoService.swift` |
| `/api/im/voice/message/{}` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/BeGapImDesk.swift`, `Core/BusinessRuntimeRouteTemplate.swift`, `Core/IMVoiceService.swift` |
| `/api/im/voice/message/{}/authorization` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/BeGapImDesk.swift`, `Core/BusinessRuntimeRouteTemplate.swift`, `Core/IMVoiceService.swift` |
| `/api/im/voice/receipt` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/BusinessRuntimeConfiguration.swift`, `Core/IMVoiceService.swift` |
| `/api/im/voice/upload` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/BusinessRuntimeConfiguration.swift`, `Core/IMVoiceService.swift` |
| `/api/im/webhook` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeWebhookRuntimeRoute.swift` |
| `/api/im/webhook/context` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `App/BeGapImDesk.swift`, `App/NativeWebhookRuntimeConfiguration.swift`, `Core/NativeWebhookFinalForwardTransport.swift`, … |
| `/api/im/webhook/subscriptions` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `App/BeGapImDesk.swift` |
| `/api/native/blacklist/current` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeBlacklistService.swift` |
| `/api/native/blacklist/list` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/NativeBlacklistService.swift` |
| `/api/native/blacklist/receipt` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeBlacklistService.swift` |
| `/api/native/blacklist/settle` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeBlacklistService.swift` |
| `/api/native/blacklist/unblock` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeBlacklistService.swift` |
| `/api/native/channels/read-through` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeChannelService.swift` |
| `/api/native/device/enroll` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeEnrollmentService.swift` |
| `/api/native/device/enrollment-challenge` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeEnrollmentService.swift` |
| `/api/native/device/revoke` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeEnrollmentService.swift` |
| `/api/native/device/status` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeEnrollmentService.swift` |
| `/api/native/home` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/PrivateHomeService.swift` |
| `/api/native/home/return` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeHomeReturnService.swift` |
| `/api/space/join-pause` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/ChannelAdmissionGovernanceClient.swift` |
| `/api/space/leave` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/ChannelAdmissionGovernanceClient.swift` |

## City play (69)

| route | player | Release | user sees | callers |
|---|---|---|---|---|
| `/api/city-game/acquisition` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityAcquisitionService.swift` |
| `/api/city-game/acquisition/command` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityGameHTTPService.swift` |
| `/api/city-game/acquisition/quote/{}` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityGameHTTPService.swift` |
| `/api/city-game/acquisition/request/{}` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityGameHTTPService.swift` |
| `/api/city-game/acquisition/state` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityGameHTTPService.swift` |
| `/api/city-game/acquisition/titles` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityGameHTTPService.swift` |
| `/api/city-game/action-budget` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityActionBudgetScopedTransport.swift` |
| `/api/city-game/action-budget/command` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityActionBudgetRecovery.swift`, `Core/CityGameHTTPService.swift` |
| `/api/city-game/action-budget/request/{}` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityActionBudgetReader.swift`, `Core/CityGameHTTPService.swift` |
| `/api/city-game/action-budget/state` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityActionBudgetReader.swift`, `Core/CityGameHTTPService.swift` |
| `/api/city-game/arrival-evidence` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityArrivalEvidenceService.swift` |
| `/api/city-game/arrival-evidence/command` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityGameHTTPService.swift` |
| `/api/city-game/arrival-evidence/evidence/{}` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityGameHTTPService.swift` |
| `/api/city-game/arrival-evidence/merchant` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityGameHTTPService.swift` |
| `/api/city-game/arrival-evidence/request/{}` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityGameHTTPService.swift` |
| `/api/city-game/arrival-evidence/state` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityGameHTTPService.swift` |
| `/api/city-game/current` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityGameHTTPService.swift` |
| `/api/city-game/dice/audit` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/DesignFixtures/NewFeatureFixtures.swift`, `Core/CityGameHTTPService.swift` |
| `/api/city-game/dice/roll` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityGameHTTPService.swift` |
| `/api/city-game/fairness/outing` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityGameHTTPService.swift` |
| `/api/city-game/fairness/report` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityGameHTTPService.swift` |
| `/api/city-game/game/action` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityGameHTTPService.swift` |
| `/api/city-game/game/action/{}` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityGameHTTPService.swift` |
| `/api/city-game/game/deltas` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityGameHTTPService.swift` |
| `/api/city-game/game/quote` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityGameHTTPService.swift` |
| `/api/city-game/game/snapshot` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityGameHTTPService.swift` |
| `/api/city-game/merchant/operations` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityMerchantOperationsService.swift` |
| `/api/city-game/merchant/operations/availability` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityGameHTTPService.swift`, `Core/CityMerchantOperationsService.swift` |
| `/api/city-game/merchant/operations/intent` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityMerchantOperationsService.swift` |
| `/api/city-game/merchant/operations/request/{}` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityGameHTTPService.swift` |
| `/api/city-game/neutral-tasks` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityNeutralTaskService.swift` |
| `/api/city-game/neutral-tasks/command` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityGameHTTPService.swift` |
| `/api/city-game/neutral-tasks/request/{}` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityGameHTTPService.swift` |
| `/api/city-game/neutral-tasks/state` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityGameHTTPService.swift` |
| `/api/city-game/onsite-tasks` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityOnsiteTaskService.swift` |
| `/api/city-game/onsite-tasks/command` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityGameHTTPService.swift` |
| `/api/city-game/onsite-tasks/request/{}` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityGameHTTPService.swift` |
| `/api/city-game/onsite-tasks/result/{}` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityGameHTTPService.swift` |
| `/api/city-game/onsite-tasks/state` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityGameHTTPService.swift` |
| `/api/city-game/participation` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityGameHTTPService.swift` |
| `/api/city-game/player-rules` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityGameHTTPService.swift`, `Core/CityPlayerRulesClient.swift` |
| `/api/city-game/points` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityGameHTTPService.swift` |
| `/api/city-game/season/current` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityGameHTTPService.swift`, `Core/CityMonopolyService.swift` |
| `/api/city-game/season/leaderboard` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityGameHTTPService.swift`, `Core/CityMonopolyService.swift` |
| `/api/city-game/state/deltas` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityOrderedMapScopedTransport.swift` |
| `/api/city-game/state/snapshot` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityCurrentSnapshotReading.swift`, `Core/CityCurrentSnapshotScopedTransport.swift`, `Core/CityOrderedMapScopedTransport.swift` |
| `/api/city-game/task-history` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityTaskHistoryService.swift` |
| `/api/city-game/team-participation` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityParticipationScopedTransport.swift` |
| `/api/city-game/team-participation/command` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityGameHTTPService.swift`, `Core/CityParticipationCommandRecovery.swift` |
| `/api/city-game/team-participation/invite` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityGameHTTPService.swift`, `Core/CityParticipationInvitationReading.swift` |
| `/api/city-game/team-participation/request/{}` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityGameHTTPService.swift` |
| `/api/city-game/team-participation/state` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityGameHTTPService.swift`, `Core/CityParticipationStateReading.swift` |
| `/api/city-game/territory/challenge/command` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityGameHTTPService.swift`, `Core/CityMonopolyService.swift` |
| `/api/city-game/territory/challenge/quote` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityGameHTTPService.swift`, `Core/CityMonopolyService.swift` |
| `/api/city-game/territory/claim/command` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityGameHTTPService.swift`, `Core/CityMonopolyService.swift` |
| `/api/city-game/territory/claim/quote` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityGameHTTPService.swift`, `Core/CityMonopolyService.swift` |
| `/api/city-game/territory/map` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityGameHTTPService.swift`, `Core/CityMonopolyService.swift` |
| `/api/city-game/territory/points` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityGameHTTPService.swift`, `Core/CityMonopolyService.swift` |
| `/api/city-game/territory/property/{}` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityGameHTTPService.swift`, `Core/CityMonopolyService.swift` |
| `/api/city-game/territory/revenue` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityGameHTTPService.swift`, `Core/CityMonopolyService.swift` |
| `/api/city-game/territory/scout` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityGameHTTPService.swift`, `Core/CityMonopolyService.swift` |
| `/api/city-game/territory/shield` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityGameHTTPService.swift`, `Core/CityMonopolyService.swift` |
| `/api/city-game/territory/upgrade/command` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityGameHTTPService.swift`, `Core/CityMonopolyService.swift` |
| `/api/city-game/territory/upgrade/quote` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityGameHTTPService.swift`, `Core/CityMonopolyService.swift` |
| `/api/city-game/{}/request/{}` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityOriginalReceiptReading.swift` |
| `/api/city-value/visits` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityPlayerValueService.swift` |
| `/api/city-value/visits/feedback` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityPlayerValueService.swift` |
| `/api/city-value/visits/services` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityPlayerValueService.swift` |
| `/api/city/walking/target` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityWalkingAuthorityReader.swift` |

## Clubs (48)

| route | player | Release | user sees | callers |
|---|---|---|---|---|
| `/api/club` | ★ | yes | refused by the production wire guard (no grant): entry hidden or "not available" | `Core/OfflineIdempotentWriteQueue.swift` |
| `/api/club/activity/cancel` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/ChannelDiscordMessaging.swift`, `Core/ClubGapClient.swift` |
| `/api/club/activity/detail` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/ChannelDiscordMessaging.swift`, `Core/ClubGapClient.swift` |
| `/api/club/activity/join` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/ChannelDiscordMessaging.swift`, `Core/ClubGapClient.swift` |
| `/api/club/badge/original-receipt` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/ClubBadgeManagementModels.swift` |
| `/api/club/calendar/events` | ★ | yes | refused by the production wire guard (no grant): entry hidden or "not available" | `Core/ClubLoopClient.swift` |
| `/api/club/calendar/feed/revoke` | ★ | yes | refused by the production wire guard (no grant): entry hidden or "not available" | `Core/ClubLoopClient.swift` |
| `/api/club/calendar/feed/status` | ★ | yes | refused by the production wire guard (no grant): entry hidden or "not available" | `Core/ClubLoopClient.swift` |
| `/api/club/calendar/feed/subscribe` | ★ | yes | refused by the production wire guard (no grant): entry hidden or "not available" | `Core/ClubLoopClient.swift` |
| `/api/club/channels` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/ChannelDiscordMessaging.swift`, `Core/ClubDetailTabs.swift`, … |
| `/api/club/event-ops/series/original-result` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/ClubSeriesOriginalResult.swift` |
| `/api/club/event/invite/{}` | ★ | yes | refused by the production wire guard (no grant): entry hidden or "not available" | `Core/ClubLoopClient.swift` |
| `/api/club/event/invite/{}/rsvp` | ★ | yes | refused by the production wire guard (no grant): entry hidden or "not available" | `Core/ClubLoopClient.swift` |
| `/api/club/event/photos` | ★ | yes | refused by the production wire guard (no grant): entry hidden or "not available" | `Core/ClubLoopClient.swift` |
| `/api/club/event/photos/add` | ★ | yes | refused by the production wire guard (no grant): entry hidden or "not available" | `Core/ClubLoopClient.swift` |
| `/api/club/event/photos/remove` | ★ | yes | refused by the production wire guard (no grant): entry hidden or "not available" | `Core/ClubLoopClient.swift` |
| `/api/club/event/rsvp` | ★ | yes | refused by the production wire guard (no grant): entry hidden or "not available" | `Core/ClubLoopClient.swift` |
| `/api/club/event/rsvp/guests` | ★ | yes | refused by the production wire guard (no grant): entry hidden or "not available" | `Core/ClubLoopClient.swift` |
| `/api/club/event/rsvp/summary` | ★ | yes | refused by the production wire guard (no grant): entry hidden or "not available" | `Core/ClubLoopClient.swift` |
| `/api/club/event/share-link` | ★ | yes | refused by the production wire guard (no grant): entry hidden or "not available" | `Core/ClubLoopClient.swift` |
| `/api/club/events` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/ChannelDiscordMessaging.swift`, `Core/ClubGapClient.swift`, … |
| `/api/club/events/Checkin` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/ChannelDiscordMessaging.swift`, `Core/ClubGapClient.swift` |
| `/api/club/events/proxy-enroll` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/ChannelDiscordMessaging.swift`, `Core/ClubGapClient.swift` |
| `/api/club/events/save` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/ChannelDiscordMessaging.swift`, `Core/ClubGapClient.swift` |
| `/api/club/group-code` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/ChannelDiscordMessaging.swift`, `Core/ClubGapClient.swift` |
| `/api/club/group-code/save` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/ChannelDiscordMessaging.swift`, `Core/ClubGapClient.swift` |
| `/api/club/join-requests/apply` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/ChannelDiscordMessaging.swift`, `Core/ClubGapClient.swift`, … |
| `/api/club/lead` | ★ | yes | **may be sent (in a production grant): master answers 404, page error state** | `App/ReviewedPlayerWriteLeases.swift`, `Core/ClubGapClient.swift` |
| `/api/club/lead/checkin` | ★ | yes | refused by the production wire guard (no grant): entry hidden or "not available" | `Core/ClubLoopClient.swift` |
| `/api/club/lead/checkin/code` | ★ | yes | refused by the production wire guard (no grant): entry hidden or "not available" | `Core/ClubLoopClient.swift` |
| `/api/club/lead/checkin/leader` | ★ | yes | refused by the production wire guard (no grant): entry hidden or "not available" | `Core/ClubLoopClient.swift` |
| `/api/club/lead/medals/my` | ★ | yes | refused by the production wire guard (no grant): entry hidden or "not available" | `Core/ClubLoopClient.swift` |
| `/api/club/notices` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/ChannelDiscordMessaging.swift`, `Core/ClubGapClient.swift` |
| `/api/club/notices/send` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/ChannelDiscordMessaging.swift`, `Core/ClubGapClient.swift` |
| `/api/club/open-settings/welcome-note-receipt` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/ClubWelcomeNoteFlow.swift` |
| `/api/club/post` | ★ | yes | **may be sent (in a production grant): master answers 404, page error state** | `App/ReviewedPlayerWriteLeases.swift`, `Core/ClubGapClient.swift` |
| `/api/club/post/operation` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/ClubGapClient.swift` |
| `/api/club/post/operation/comment` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/ClubGapClient.swift` |
| `/api/club/post/operation/receipt` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/ClubCommunityPendingJournal.swift` |
| `/api/club/roles` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/ClubGapClient.swift` |
| `/api/club/settings/notify-level` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeChannelNotificationFinalForward.swift`, `Core/NativeChannelNotificationService.swift` |
| `/api/club/settlements` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/ChannelDiscordMessaging.swift` |
| `/api/club/settlements/export` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/ChannelDiscordMessaging.swift`, `Core/ClubGapClient.swift` |
| `/api/club/workbench` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/ChannelDiscordMessaging.swift`, `Core/ClubGapClient.swift` |
| `/api/join-request/approve` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/ChannelAdmissionGovernanceClient.swift` |
| `/api/join-request/cancel` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/ChannelAdmissionGovernanceClient.swift` |
| `/api/join-request/reject` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/ChannelAdmissionGovernanceClient.swift` |
| `/api/join-request/submit` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/ChannelAdmissionGovernanceClient.swift` |

## Community safety (1)

| route | player | Release | user sees | callers |
|---|---|---|---|---|
| `/api/ugc/block` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/PublishTopicAndCommentModerationSectionView.swift` |

## Community square (1)

| route | player | Release | user sees | callers |
|---|---|---|---|---|
| `/api/v1/community` | ★ | yes | refused by the production wire guard (no grant): entry hidden or "not available" | `Core/CommunityV1Wire.swift`, `Core/OwnerDecisionGuards.swift` |

## Creator studio (7)

| route | player | Release | user sees | callers |
|---|---|---|---|---|
| `/api/creator/analytics/post-game-outcome` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `App/AppCompositionRoot.swift`, `App/ReviewedPlayerWriteLeases.swift`, `Core/CreatorStudioContracts.swift` |
| `/api/creator/feedback` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `App/AppCompositionRoot.swift`, `App/ReviewedPlayerWriteLeases.swift`, `Core/CreatorStudioContracts.swift` |
| `/api/creator/maintenance/requests` |  | yes | refused by the production wire guard (no grant): entry hidden or "not available" | `Core/CreatorStudioContracts.swift` |
| `/api/creator/maintenance/requests/{}` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift` |
| `/api/creator/maintenance/tickets` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `App/AppCompositionRoot.swift`, `App/ReviewedPlayerWriteLeases.swift`, `Core/CreatorStudioContracts.swift`, … |
| `/api/creator/maintenance/tickets/{}` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift` |
| `/api/creator/maintenance/tickets/{}/close` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift` |

## Creator: analytics (1)

| route | player | Release | user sees | callers |
|---|---|---|---|---|
| `/api/author/topic/{}/funnel` |  | yes | refused by the production wire guard (no grant): entry hidden or "not available" | `Core/CityRetentionService.swift` |

## Creator: topic release (8)

| route | player | Release | user sees | callers |
|---|---|---|---|---|
| `/api/approved-topic-release/v1/prepare` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/ApprovedTopicReleaseDomain.swift`, `Core/ApprovedTopicReleaseSyntheticFixtures.swift` |
| `/api/approved-topic-release/v1/publish` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/ApprovedTopicReleasePublicationClient.swift`, `Core/ApprovedTopicReleasePublicationSynthetic.swift` |
| `/api/approved-topic-release/v1/review/current` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/ApprovedTopicReviewRequest.swift` |
| `/api/approved-topic-release/v1/review/prepare` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/ApprovedTopicReviewRequest.swift` |
| `/api/approved-topic-release/v1/review/sources` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/ApprovedTopicReviewRequest.swift` |
| `/api/approved-topic-release/v1/review/status` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/ApprovedTopicReviewRequest.swift` |
| `/api/approved-topic-release/v1/review/submit` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/ApprovedTopicReviewRequest.swift` |
| `/api/approved-topic-release/v1/status` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/ApprovedTopicReleasePublicationClient.swift`, `Core/ApprovedTopicReleasePublicationSynthetic.swift` |

## Free exploration (6)

| route | player | Release | user sees | callers |
|---|---|---|---|---|
| `/api/free-explore/bundle/order/refund` | ★ | yes | money route: closed by `ReleaseMoneyWriteSwitch` / forced off unless its switch is on | `App/BundleRefundTransport.swift` |
| `/api/free-explore/bundle/renewal-intent` | ★ | yes | refused by the production wire guard (no grant): entry hidden or "not available" | `App/BundleCommerceMount.swift` |
| `/api/free-explore/bundle/shelf` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/BundleCommerceMount.swift` |
| `/api/free-explore/bundle/transfer` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/BundleCommerceMount.swift`, `App/BundleTransferTransport.swift` |
| `/api/free-explore/bundle/voucher` | ★ | yes | refused by the production wire guard (no grant): entry hidden or "not available" | `App/BundleCommerceMount.swift` |
| `/api/free-explore/bundle/voucher/appeal` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/BundleAppealTransport.swift`, `App/BundleCommerceMount.swift` |

## Friends and teams (53)

| route | player | Release | user sees | callers |
|---|---|---|---|---|
| `/api/friend/accept` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeFriendService.swift` |
| `/api/friend/cancel` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeFriendService.swift` |
| `/api/friend/channel-invite` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift` |
| `/api/friend/channel-invite/batch` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeFriendChannelInviteService.swift` |
| `/api/friend/channel-invite/command` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeFriendChannelInviteService.swift` |
| `/api/friend/channel-invite/landing` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeFriendChannelInviteService.swift` |
| `/api/friend/channel-invite/mine` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeFriendChannelInviteService.swift` |
| `/api/friend/channel-invite/notice` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeFriendChannelInviteService.swift` |
| `/api/friend/channel-invite/picker` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeFriendChannelInviteService.swift` |
| `/api/friend/channel-invite/receipt` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeFriendChannelInviteService.swift` |
| `/api/friend/directory` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeFriendDirectoryService.swift` |
| `/api/friend/directory/detail` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeFriendDirectoryService.swift` |
| `/api/friend/group/delete` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeFriendMetadataContracts.swift` |
| `/api/friend/group/list` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeFriendMetadataService.swift` |
| `/api/friend/group/save` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeFriendMetadataContracts.swift` |
| `/api/friend/list` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeFriendService.swift` |
| `/api/friend/metadata` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeFriendMetadataService.swift` |
| `/api/friend/metadata/receipt` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeFriendMetadataService.swift` |
| `/api/friend/metadata/settle` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeFriendMetadataService.swift`, `Core/OfflineIdempotentWriteQueue.swift` |
| `/api/friend/progress` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeFriendProgressService.swift` |
| `/api/friend/receipt` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeFriendService.swift` |
| `/api/friend/reject` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeFriendService.swift` |
| `/api/friend/relationship` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeFriendRemovalService.swift`, `Core/NativeFriendService.swift` |
| `/api/friend/remark` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeFriendMetadataContracts.swift` |
| `/api/friend/removal/receipt` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeFriendRemovalService.swift` |
| `/api/friend/removal/settle` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeFriendRemovalService.swift`, `Core/OfflineIdempotentWriteQueue.swift` |
| `/api/friend/remove` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeFriendRemovalService.swift` |
| `/api/friend/request` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeFriendService.swift` |
| `/api/friend/requests` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeFriendService.swift` |
| `/api/friend/team-invite` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift` |
| `/api/friend/team-invite/landing` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeFriendTeamInviteService.swift` |
| `/api/friend/team-invite/mine` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeFriendTeamInviteService.swift` |
| `/api/friend/team-invite/picker` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeFriendTeamInviteService.swift` |
| `/api/invite/revoke` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/ChannelAdmissionGovernanceClient.swift` |
| `/api/team/area/consent` | ★ | yes | **may be sent (in a production grant): master answers 404, page error state** | `App/DesignFixtures/GParityFixtures.swift`, `App/ReviewedPlayerWriteLeases.swift`, `Core/PlayerGapRoutes.swift` |
| `/api/team/area/state` | ★ | yes | **may be sent (in a production grant): master answers 404, page error state** | `App/DesignFixtures/GParityFixtures.swift`, `App/ReviewedPlayerWriteLeases.swift`, `Core/PlayerGapRoutes.swift` |
| `/api/team/area/sync` | ★ | yes | **may be sent (in a production grant): master answers 404, page error state** | `App/DesignFixtures/GParityFixtures.swift`, `App/ReviewedPlayerWriteLeases.swift`, `Core/PlayerGapRoutes.swift` |
| `/api/team/original-request` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeFriendTeamInviteService.swift` |
| `/api/team/pickup/create` | ★ | yes | refused by the production wire guard (no grant): entry hidden or "not available" | `Core/ClubLoopClient.swift` |
| `/api/team/pickup/join` | ★ | yes | refused by the production wire guard (no grant): entry hidden or "not available" | `Core/ClubLoopClient.swift` |
| `/api/team/pickup/list` | ★ | yes | refused by the production wire guard (no grant): entry hidden or "not available" | `Core/ClubLoopClient.swift` |
| `/api/team/pool` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/DesignFixtures/Cur3UITestFixtures.swift`, `App/DesignFixtures/CurFixtures8.swift`, `App/ReviewedPlayerWriteLeases.swift`, … |
| `/api/team/pool/hint` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/DesignFixtures/Cur3UITestFixtures.swift`, `App/ReviewedPlayerWriteLeases.swift`, `Core/TeamPool.swift` |
| `/api/team/pool/requests/{}` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/TeamPool.swift` |
| `/api/team/pool/skip` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/DesignFixtures/Cur3UITestFixtures.swift`, `App/ReviewedPlayerWriteLeases.swift`, `Core/TeamPool.swift` |
| `/api/team/pool/timer/start` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/TeamPool.swift` |
| `/api/team/social/director` | ★ | yes | **may be sent (in a production grant): master answers 404, page error state** | `App/ReviewedPlayerWriteLeases.swift`, `Core/TeamSocial.swift` |
| `/api/team/social/imposter` | ★ | yes | **may be sent (in a production grant): master answers 404, page error state** | `App/ReviewedPlayerWriteLeases.swift`, `Core/TeamSocial.swift` |
| `/api/team/social/state` | ★ | yes | **may be sent (in a production grant): master answers 404, page error state** | `App/ReviewedPlayerWriteLeases.swift`, `Core/TeamSocial.swift` |
| `/api/team/social/sync` | ★ | yes | **may be sent (in a production grant): master answers 404, page error state** | `App/ReviewedPlayerWriteLeases.swift`, `Core/TeamSocial.swift` |
| `/api/team/social/vote/cast` | ★ | yes | **may be sent (in a production grant): master answers 404, page error state** | `App/ReviewedPlayerWriteLeases.swift`, `Core/TeamSocial.swift` |
| `/api/team/social/vote/close` | ★ | yes | **may be sent (in a production grant): master answers 404, page error state** | `App/ReviewedPlayerWriteLeases.swift`, `Core/TeamSocial.swift` |
| `/api/team/social/vote/open` | ★ | yes | **may be sent (in a production grant): master answers 404, page error state** | `App/ReviewedPlayerWriteLeases.swift`, `Core/TeamSocial.swift` |

## Game import (external games) (9)

| route | player | Release | user sees | callers |
|---|---|---|---|---|
| `/api/external-game/catalog/{}/monetization` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/ExternalGameReviewClient.swift` |
| `/api/external-game/creator/summary` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/ExternalGameReviewClient.swift` |
| `/api/external-game/entitlements/mine` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/ExternalGameReviewClient.swift` |
| `/api/external-game/nodes/{}/binding` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/ExternalGameReviewClient.swift` |
| `/api/external-game/orders` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/ExternalGameReviewClient.swift` |
| `/api/external-game/orders/{}` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/ExternalGameReviewClient.swift` |
| `/api/external-game/orders/{}/confirm-test` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/ExternalGameReviewClient.swift` |
| `/api/external-game/sessions/start` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/ExternalGameReviewClient.swift` |
| `/api/external-game/sessions/{}/result` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/ExternalGameReviewClient.swift` |

## Growth (4)

| route | player | Release | user sees | callers |
|---|---|---|---|---|
| `/api/growth/leaderboard/anonymous` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/GrowthCenterService.swift`, `Core/RePoint04GrowthLeaderboard.swift` |
| `/api/progress/meter` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeChannelProgressFinalForward.swift`, `Core/NativeChannelProgressService.swift` |
| `/api/progress/requests` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeChannelProgressFinalForward.swift`, `Core/NativeProgressPrivacyContracts.swift` |
| `/api/progress/requests/{}` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeChannelProgressService.swift` |

## Marketing and coupons (4)

| route | player | Release | user sees | callers |
|---|---|---|---|---|
| `/api/coupon` | ★ | yes | **may be sent (in a production grant): master answers 404, page error state** | `App/ReviewedPlayerWriteLeases.swift` |
| `/api/coupon/command-receipt` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/AppCompositionRoot.swift`, `App/CouponRuntimeFixture.swift`, `Core/CouponCommandReceipts.swift`, … |
| `/api/marketing/product` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/PWaveReader.swift` |
| `/api/marketing/product/gifts/{}/resend` | ★ | yes | refused by the production wire guard (no grant): entry hidden or "not available" | `Core/PlatformPass.swift` |

## Merchant (29)

| route | player | Release | user sees | callers |
|---|---|---|---|---|
| `/api/merchant/authoring/draft-selection/list` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/ProjectMerchantDraftSelection.swift` |
| `/api/merchant/authoring/draft-selection/resolve` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/ProjectMerchantDraftSelection.swift` |
| `/api/merchant/authoring/drafts` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/MerchantAuthoringService.swift` |
| `/api/merchant/authoring/drafts/{}` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/MerchantAuthoringService.swift` |
| `/api/merchant/authoring/environment` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/MerchantAuthoringService.swift` |
| `/api/merchant/authoring/jobs` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/MerchantAuthoringService.swift` |
| `/api/merchant/authoring/jobs/cancel` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/MerchantAuthoringService.swift`, `Core/OfflineIdempotentWriteQueue.swift` |
| `/api/merchant/authoring/main-line` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/MerchantAuthoringService.swift` |
| `/api/merchant/authoring/player` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/MerchantGamePlayerReadGrant.swift` |
| `/api/merchant/authoring/player/{}/game` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/MerchantGamePlayer.swift`, `Core/MerchantGamePlayerReadGrant.swift` |
| `/api/merchant/authoring/player/{}/requests/{}` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/MerchantGamePlayer.swift`, `Core/MerchantGamePlayerReadGrant.swift` |
| `/api/merchant/authoring/public` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/MerchantAuthoringService.swift` |
| `/api/merchant/authoring/releases` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/MerchantAuthoringService.swift`, `Core/OfflineIdempotentWriteQueue.swift` |
| `/api/merchant/authoring/releases/{}/withdraw` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/MerchantAuthoringService.swift` |
| `/api/merchant/city-value/event/{}/benefit` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityMerchantValueService.swift` |
| `/api/merchant/city-value/events` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityMerchantValueService.swift` |
| `/api/merchant/city-value/report` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityMerchantValueService.swift` |
| `/api/merchant/city-value/result/{}` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityMerchantValueService.swift` |
| `/api/merchant/crm/customers` |  | yes | refused by the production wire guard (no grant): entry hidden or "not available" | `Core/MerchantEngagementProduction.swift` |
| `/api/merchant/crm/marketing-consents/result` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/MerchantMarketingConsentOriginal.swift` |
| `/api/merchant/insight` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `App/MerchantDecorAndShopApplyWizardSectionView.swift`, `Core/Adapt2MerchantTopicRoutes.swift`, `Core/MerchantAndPublishAuthoringAudit.swift` |
| `/api/merchant/npc/avatar/generate` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/MerchantBusinessMutation.swift`, `Core/MerchantNPCAuthenticatedTransport.swift`, `Core/MerchantNPCHTTP.swift` |
| `/api/merchant/npc/avatar/status` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/MerchantOperationsService.swift` |
| `/api/merchant/npc/knowledge-review` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/MerchantNPCKnowledgeReviewWriter.swift` |
| `/api/merchant/npc/knowledge-review/request` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/MerchantNPCKnowledgeReviewWriter.swift` |
| `/api/merchant/npc/voice/revoke` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/Adapt2MerchantTopicRoutes.swift`, `Core/MerchantBusinessMutation.swift`, `Core/MerchantNPCAuthenticatedTransport.swift`, … |
| `/api/merchant/npc/voice/script` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/MerchantNPCAuthenticatedTransport.swift`, `Core/MerchantNPCHTTP.swift` |
| `/api/merchant/poi/detail` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `App/MerchantDecorAndShopApplyWizardSectionView.swift`, `Core/Adapt2MerchantTopicRoutes.swift`, `Core/MerchantAndPublishAuthoringAudit.swift` |
| `/api/merchant/shop/apply` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `App/MerchantDecorAndShopApplyWizardSectionView.swift`, `Core/Adapt2MerchantTopicRoutes.swift`, `Core/MerchantAndPublishAuthoringAudit.swift` |

## Merchant cooperation (1)

| route | player | Release | user sees | callers |
|---|---|---|---|---|
| `/api/coop` |  | yes | **may be sent (in a production grant): master answers 404, page error state** | `App/ReviewedPlayerWriteLeases.swift`, `Core/ClubGapClient.swift` |

## Official events (2)

| route | player | Release | user sees | callers |
|---|---|---|---|---|
| `/api/official/v2/events` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/AppCompositionRoot+ReviewedRoutes.swift` |
| `/api/official/v2/organizer-invites/{}/{})` |  | yes | refused by the production wire guard (no grant): entry hidden or "not available" | `Core/OfficialActionContracts.swift` |

## Onboarding (3)

| route | player | Release | user sees | callers |
|---|---|---|---|---|
| `/api/onboarding/get` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeChannelOnboarding.swift` |
| `/api/onboarding/submit` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeChannelOnboarding.swift` |
| `/api/welcome-screen/get` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeChannelWelcome.swift` |

## Other (club-compensation) (1)

| route | player | Release | user sees | callers |
|---|---|---|---|---|
| `/api/club-compensation/quality/evidence` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/ClubGapClient.swift`, `Core/ClubGovernanceCommands.swift` |

## Other (compliance) (1)

| route | player | Release | user sees | callers |
|---|---|---|---|---|
| `/api/compliance/usage-records` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/UsageConsentRead.swift` |

## Other (creativesquare) (1)

| route | player | Release | user sees | callers |
|---|---|---|---|---|
| `/api/creativesquare` | ★ | yes | refused by the production wire guard (no grant): entry hidden or "not available" | `Core/OwnerDecisionGuards.swift` |

## Other (device) (2)

| route | player | Release | user sees | callers |
|---|---|---|---|---|
| `/api/device/push-token` | ★ | yes | refused by the production wire guard (no grant): entry hidden or "not available" | `Core/DevicePushTokenUpload.swift` |
| `/api/device/push-token/revoke` | ★ | yes | refused by the production wire guard (no grant): entry hidden or "not available" | `CheinUI/Sources/L02Discover/U3PushModel.swift` |

## Other (festival) (2)

| route | player | Release | user sees | callers |
|---|---|---|---|---|
| `/api/festival/calendar` | ★ | yes | refused by the production wire guard (no grant): entry hidden or "not available" | `Core/CityRetentionService.swift` |
| `/api/festival/overlay` | ★ | yes | refused by the production wire guard (no grant): entry hidden or "not available" | `Core/CityRetentionService.swift` |

## Other (live-activity) (1)

| route | player | Release | user sees | callers |
|---|---|---|---|---|
| `/api/live-activity/token` | ★ | yes | refused by the production wire guard (no grant): entry hidden or "not available" | `Core/QuestPlanActivityTokenService.swift` |

## Other (meetup) (1)

| route | player | Release | user sees | callers |
|---|---|---|---|---|
| `/api/meetup/album` | ★ | yes | refused by the production wire guard (no grant): entry hidden or "not available" | `CheinUI/Sources/L08Clubs/MeetupAlbumSource.swift` |

## Other (project) (3)

| route | player | Release | user sees | callers |
|---|---|---|---|---|
| `/api/project/state-requests/context` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/BusinessRuntimeConfiguration.swift`, `Core/ProjectStateRequestContract.swift`, `Core/PublishingTabRoutes.swift` |
| `/api/project/state-requests/read` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/BusinessRuntimeConfiguration.swift`, `Core/ProjectStateRequestContract.swift`, `Core/PublishingTabRoutes.swift` |
| `/api/project/state-requests/submit` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/BusinessRuntimeConfiguration.swift`, `Core/ProjectStateRequestContract.swift`, `Core/PublishingTabRoutes.swift` |

## Other (retention) (4)

| route | player | Release | user sees | callers |
|---|---|---|---|---|
| `/api/retention/daily-question` | ★ | yes | refused by the production wire guard (no grant): entry hidden or "not available" | `Core/CityRetentionService.swift` |
| `/api/retention/daily-question/answer` | ★ | yes | refused by the production wire guard (no grant): entry hidden or "not available" | `Core/CityRetentionService.swift` |
| `/api/retention/daily-question/grid` | ★ | yes | refused by the production wire guard (no grant): entry hidden or "not available" | `Core/CityRetentionService.swift` |
| `/api/retention/streak` | ★ | yes | refused by the production wire guard (no grant): entry hidden or "not available" | `Core/CityRetentionService.swift` |

## Other (video-bounty) (1)

| route | player | Release | user sees | callers |
|---|---|---|---|---|
| `/api/video-bounty/accrual` | ★ | yes | refused by the production wire guard (no grant): entry hidden or "not available" | `Core/OfflineIdempotentWriteQueue.swift` |

## Payment (closed) (6)

| route | player | Release | user sees | callers |
|---|---|---|---|---|
| `/api/pay/alipay/order` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/AlipayAppPay.swift` |
| `/api/pay/alipay/query` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/AlipayAppPay.swift` |
| `/api/pay/create` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `App/RegionalEndpointAllowlistSectionView.swift`, `Core/RegionalEndpointAllowlistAudit.swift` |
| `/api/pay/stripe/applepay` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/StripePayContracts.swift` |
| `/api/pay/stripe/checkout` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/StripePayContracts.swift` |
| `/api/pay/stripe/intent` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/StripePayContracts.swift` |

## Play runtime (19)

| route | player | Release | user sees | callers |
|---|---|---|---|---|
| `/api/play/advanced/time-window` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativePlatformService.swift` |
| `/api/play/city-orientation/answer` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityOrientationTaskOriginalTransport.swift` |
| `/api/play/city-orientation/receipt` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityOrientationTaskOriginalTransport.swift` |
| `/api/play/crew/create` | ★ | yes | refused by the production wire guard (no grant): entry hidden or "not available" | `App/CheinDataL19CityPlayLive.swift` |
| `/api/play/crew/join` | ★ | yes | refused by the production wire guard (no grant): entry hidden or "not available" | `App/CheinDataL19CityPlayLive.swift` |
| `/api/play/crew/leave` | ★ | yes | refused by the production wire guard (no grant): entry hidden or "not available" | `App/CheinDataL19CityPlayLive.swift` |
| `/api/play/crew/status` | ★ | yes | refused by the production wire guard (no grant): entry hidden or "not available" | `App/CheinDataL19CityPlayLive.swift` |
| `/api/play/egg/collect` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/JourneyContentService.swift` |
| `/api/play/environment` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/PlayEnvironmentService.swift` |
| `/api/play/invites` | ★ | yes | refused by the production wire guard (no grant): entry hidden or "not available" | `App/CheinDataL19CityPlayLive.swift` |
| `/api/play/invites/{}/accept` | ★ | yes | refused by the production wire guard (no grant): entry hidden or "not available" | `App/CheinDataL19CityPlayLive.swift` |
| `/api/play/invites/{}/cancel` | ★ | yes | refused by the production wire guard (no grant): entry hidden or "not available" | `App/CheinDataL19CityPlayLive.swift` |
| `/api/play/invites/{}/decline` | ★ | yes | refused by the production wire guard (no grant): entry hidden or "not available" | `App/CheinDataL19CityPlayLive.swift` |
| `/api/play/people/{}/block` | ★ | yes | refused by the production wire guard (no grant): entry hidden or "not available" | `App/CheinDataL19CityPlayLive.swift` |
| `/api/play/people/{}/report` | ★ | yes | refused by the production wire guard (no grant): entry hidden or "not available" | `App/CheinDataL19CityPlayLive.swift` |
| `/api/play/presence` | ★ | yes | refused by the production wire guard (no grant): entry hidden or "not available" | `App/CheinDataL19CityPlayLive.swift` |
| `/api/play/presence/leave` | ★ | yes | refused by the production wire guard (no grant): entry hidden or "not available" | `App/CheinDataL19CityPlayLive.swift` |
| `/api/play/reactive/line` | ★ | yes | refused by the production wire guard (no grant): entry hidden or "not available" | `Core/JourneyContentService.swift` |
| `/api/play/route-action` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/PlayRouteMapView.swift` |

## Privacy and settings (6)

| route | player | Release | user sees | callers |
|---|---|---|---|---|
| `/api/privacy/analytics/set` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/PrivacyAnalyticsPreference.swift` |
| `/api/privacy/analytics/state` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/PrivacyAnalyticsPreference.swift` |
| `/api/privacy/data-copy/download` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `CheinUI/Sources/L15Account/MyDataCopyModel.swift` |
| `/api/privacy/data-copy/request` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `CheinUI/Sources/L15Account/MyDataCopyModel.swift` |
| `/api/privacy/data-copy/status` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `CheinUI/Sources/L15Account/MyDataCopyModel.swift` |
| `/api/privacy/progress` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeChannelProgressFinalForward.swift`, `Core/NativeChannelProgressService.swift`, `Core/NativeProgressPrivacyContracts.swift` |

## Rewards (22)

| route | player | Release | user sees | callers |
|---|---|---|---|---|
| `/api/reward-pledge` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/RewardPledge.swift` |
| `/api/reward-pledge/awards` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/RewardPledge.swift` |
| `/api/reward-pledge/drafts` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/RewardPledge.swift` |
| `/api/reward-pledge/fulfilment/awards` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/RewardPledge.swift` |
| `/api/reward-pledge/fulfilment/expire` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/RewardPledge.swift` |
| `/api/reward-pledge/fulfilment/preview` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/RewardPledge.swift` |
| `/api/reward-pledge/fulfilment/redeem` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/RewardPledge.swift` |
| `/api/reward-pledge/fulfilment/resolve` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/RewardPledge.swift` |
| `/api/reward-pledge/ops` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/RewardPledge.swift` |
| `/api/reward-pledge/pledges` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/RewardPledge.swift` |
| `/api/reward-pledge/review` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/RewardPledge.swift` |
| `/api/reward-pledge/versions` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift` |
| `/api/reward-pledge/versions/{}/hold` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/RewardPledge.swift` |
| `/api/reward-pledge/versions/{}/withdraw` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/RewardPledge.swift` |
| `/api/rewards/noncash` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/NonCashRewardService.swift`, `Core/RewardPledge.swift` |
| `/api/rewards/noncash/cases` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/RewardPledge.swift` |
| `/api/rewards/noncash/claims` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/RewardPledge.swift` |
| `/api/rewards/noncash/claims/recover` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/OfflineIdempotentWriteQueue.swift`, `Core/RewardPledge.swift` |
| `/api/rewards/noncash/subjects` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift` |
| `/api/rewards/noncash/subjects/{}` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/RewardPledge.swift` |
| `/api/rewards/noncash/versions` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift` |
| `/api/rewards/noncash/versions/{}` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/RewardPledge.swift` |

## Roam / walk / map (7)

| route | player | Release | user sees | callers |
|---|---|---|---|---|
| `/api/location-share/personal` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/PersonalLocationShareHTTPService.swift` |
| `/api/map/public-layers` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/AppCompositionRoot.swift`, `App/AppSession.swift`, `Core/MapPublicLayerAdapter.swift`, … |
| `/api/roam/territory/checkin` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityGameHTTPService.swift`, `Core/RoamTerritoryService.swift` |
| `/api/roam/territory/claim` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/CityGameHTTPService.swift`, `Core/RoamTerritoryService.swift` |
| `/api/roam/territory/leaderboard` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/DesignFixtures/NewFeatureFixtures.swift`, `Core/CityGameHTTPService.swift`, `Core/RoamTerritoryService.swift` |
| `/api/roam/territory/my` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/DesignFixtures/NewFeatureFixtures.swift`, `Core/CityGameHTTPService.swift`, `Core/RoamTerritoryService.swift` |
| `/api/roam/territory/nearby` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/DesignFixtures/NewFeatureFixtures.swift`, `Core/CityGameHTTPService.swift`, `Core/RoamTerritoryService.swift` |

## Support (1)

| route | player | Release | user sees | callers |
|---|---|---|---|---|
| `/api/support/tickets` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/SupportTicketReadContracts.swift` |

## Templates (2)

| route | player | Release | user sees | callers |
|---|---|---|---|---|
| `/api/template/author-requests/read` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/TemplateAuthoringRequestReceipt.swift` |
| `/api/template/author-requests/submit` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/OfflineIdempotentWriteQueue.swift`, `Core/TemplateAuthoringRequestReceipt.swift` |

## Topics (play content) (14)

| route | player | Release | user sees | callers |
|---|---|---|---|---|
| `/api/topic/attribute-author` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeAttributeAuthorExtendedContract.swift`, `Core/NativeAttributeAuthorHostTransport.swift`, `Core/NativeAttributeAuthorRuntimeConfiguration.swift`, … |
| `/api/topic/attribute-author/references` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeAttributeAuthorExtendedContract.swift`, `Core/NativeAttributeAuthorHostTransport.swift`, `Core/NativeAttributeAuthorRuntimeConfiguration.swift`, … |
| `/api/topic/attribute-author/request` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeAttributeAuthorExtendedContract.swift`, `Core/NativeAttributeAuthorHostTransport.swift`, `Core/NativeAttributeAuthorRuntimeConfiguration.swift` |
| `/api/topic/attribute-author/validate` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeAttributeAuthorExtendedContract.swift`, `Core/NativeAttributeAuthorHostTransport.swift`, `Core/NativeAttributeAuthorRuntimeConfiguration.swift`, … |
| `/api/topic/cover` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/OwnedTopicCoverCompositionRoute.swift` |
| `/api/topic/cover/selection` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/OwnedTopicCoverClient.swift` |
| `/api/topic/cover/selection/current` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/OwnedTopicCoverClient.swift` |
| `/api/topic/cover/selection/status` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/OwnedTopicCoverClient.swift` |
| `/api/topic/cover/upload` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/OwnedTopicCoverClient.swift` |
| `/api/topic/cover/{}/content` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/ApprovedTopicReviewSynthetic.swift`, `Core/ApprovedTopicSelectedCover.swift`, `Core/OwnedTopicCoverContracts.swift` |
| `/api/topic/edit-requests/read` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/ProjectEditRequestContract.swift` |
| `/api/topic/edit-requests/resume-post-processing` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/ProjectEditRequestContract.swift` |
| `/api/topic/edit-requests/submit` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/ProjectEditRequestContract.swift` |
| `/api/topic/module-preflight` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/NativeAttributeAuthorHostTransport.swift`, `Core/NativeAttributeAuthorRuntimeConfiguration.swift`, `Core/NativeAttributeAuthorService.swift` |

## Upload and common (1)

| route | player | Release | user sees | callers |
|---|---|---|---|---|
| `/api/common/uploadOSS/receipt` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/BusinessRuntimeConfiguration.swift` |

## Wallet (closed) (2)

| route | player | Release | user sees | callers |
|---|---|---|---|---|
| `/api/asset/withdraw` |  | yes | refused before sending (marked missing): entry hidden or "not available" | `App/RegionalEndpointAllowlistSectionView.swift`, `Core/OfflineIdempotentWriteQueue.swift`, `Core/RegionalEndpointAllowlistAudit.swift` |
| `/api/fund/preflight` |  | yes | money route: closed by `ReleaseMoneyWriteSwitch` / forced off unless its switch is on | `Core/OfflineIdempotentWriteQueue.swift` |

## Workshop (mods) (22)

| route | player | Release | user sees | callers |
|---|---|---|---|---|
| `/api/mod-commerce` | ★ | yes | **may be sent (in a production grant): master answers 404, page error state** | `App/ReviewedPlayerWriteLeases.swift` |
| `/api/mod-installation` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift` |
| `/api/mod-owned-report` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/UGCContentSafetyService.swift` |
| `/api/mod-settlement/mine` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/ModSettlementService.swift` |
| `/api/mod-settlement/mine/income` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift`, `Core/ModSettlementService.swift` |
| `/api/mod-upgrade` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift` |
| `/api/workshop/creator/pending-packages` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift` |
| `/api/workshop/creator/public-theme-use` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift` |
| `/api/workshop/owned` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift` |
| `/api/workshop/owned/detail` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/WorkshopOwnedReadRoute.swift` |
| `/api/workshop/owned/list` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/WorkshopOwnedReadRoute.swift` |
| `/api/workshop/owned/package` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/WorkshopOwnedPackageService.swift` |
| `/api/workshop/purchased` | ★ | yes | **may be sent (in a production grant): master answers 404, page error state** | `App/ReviewedPlayerWriteLeases.swift` |
| `/api/workshop/purchased/install` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift` |
| `/api/workshop/purchased/professional-operations` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift` |
| `/api/workshop/purchased/professional-operations/cancel` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/WorkshopPaidProfessionalService.swift` |
| `/api/workshop/purchased/professional-operations/history` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/WorkshopPaidProfessionalService.swift` |
| `/api/workshop/purchased/professional-operations/status` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/WorkshopPaidProfessionalService.swift` |
| `/api/workshop/purchased/professional-operations/submit` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/WorkshopPaidProfessionalService.swift` |
| `/api/workshop/purchased/professional-targets` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `App/ReviewedPlayerWriteLeases.swift` |
| `/api/workshop/purchased/professional-targets/detail` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/WorkshopPaidProfessionalService.swift` |
| `/api/workshop/purchased/professional-targets/list` | ★ | yes | refused before sending (marked missing): entry hidden or "not available" | `Core/WorkshopPaidProfessionalService.swift` |

## Only in route tables, no caller (61)

These rows are in `ChinaReviewedRouteCapability`, `RePoint10Routes` or the TEST-only list, and no app code names them. The table refuses them, so the user sees nothing.

`/api/cart`, `/api/cart/add`, `/api/channel-platform/admission/requests`, `/api/channel-platform/governance/moderation/requests`, `/api/channel-platform/governance/reports/requests`, `/api/channel-platform/governance/requests`, `/api/channel-platform/requests`, `/api/channel/{}/board/{}/detail`, `/api/channel/{}/board/{}/me/best`, `/api/channel/{}/board/{}/me/recent`, `/api/channel/{}/board/{}/top`, `/api/channels/{}/member-state`, `/api/club/update`, `/api/coop/candidates/reject`, `/api/im/appeals/{}`, `/api/im/chain`, `/api/im/channel`, `/api/im/file/delete`, `/api/im/file/message`, `/api/im/moderation`, `/api/im/notification-requests`, `/api/im/roles/{}`, `/api/im/video/delete`, `/api/im/video/message`, `/api/im/voice/delete`, `/api/im/voice/message`, `/api/im/webhook/endpoints`, `/api/im/webhook/endpoints/{}`, `/api/im/webhook/endpoints/{}/logs`, `/api/im/webhook/endpoints/{}/rotate-token`, `/api/im/webhook/subscriptions/{}`, `/api/im/webhook/subscriptions/{}/deliveries`, `/api/im/webhook/subscriptions/{}/deliveries/{}/retry`, `/api/im/webhook/subscriptions/{}/rotate-secret`, `/api/im/webhook/subscriptions/{}/test`, `/api/invoice`, `/api/location-share/personal/context`, `/api/location-share/personal/grants`, `/api/location-share/personal/grants/{}/observations`, `/api/location-share/personal/owned`, `/api/location-share/personal/received`, `/api/location-share/personal/received/events`, `/api/location-share/personal/requests/{}`, `/api/location-share/personal/requests/{}/revoke`, `/api/merchant`, `/api/merchant/offer-withdrawal/request/current`, `/api/merchant/offer-withdrawal/request/result`, `/api/merchant/offer-withdrawal/request/withdraw`, `/api/mod-commerce/native-transactions/restore`, `/api/mod-commerce/orders`, `/api/native/home/return/account`, `/api/native/home/return/policy`, `/api/native/home/return/receipt`, `/api/native/home/return/restore`, `/api/native/home/return/runs`, `/api/native/home/return/verify`, `/api/official/v2/events/{}`, `/api/rewards/noncash/{}`, `/api/support/tickets/detail`, `/api/support/tickets/list`, `/api/topic/detail`
