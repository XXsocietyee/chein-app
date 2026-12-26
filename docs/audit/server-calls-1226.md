# App ↔ server fit audit, 2026-12-26

Read-only check of every server call the iPhone app can make, matched against the server code.

- App: `ui/batch-1222-b32` at `915faa21f8a1f10d139b1ccd22d7ddc74d08c8b8`
- Server: `master` at `58136441b6a28c0437c4f24fb12252725851df17`

Status: IN PROGRESS. Done so far: sign-in and account, messages, events and sign-up, home and search, profile and settings.

Severity: P1 = page or flow cannot be used, or data is lost.
P2 = wrong or missing content. P3 = small.

App paths are under the app repo. Server files are under `chengyinhub-admin/src/main/java/com/chengyinhub/web/controller/`
unless a longer path is given (services: `chengyinhub-system/src/main/java/`).

## 1. Findings (worst first)

| # | Sev | Page | What the user sees | App file:line | Server file:line | Fix in | Suggestion |
|---|---|---|---|---|---|---|---|
| 1 | P2 | Chat page, quiet re-read | If more than 30 messages arrive between two re-reads, the ones in between never show until the chat is reopened | App/CheinDataL06MessagesLive.swift:448; Core/MessagingHistory.swift:24 | ApiImController.java:78-92 (`after_id`, `nextAfter`, `hasMore`) | APP | Re-read with after_id = newest held id and loop while hasMore |
| 2 | P2 | Orders, request refund | Page promises the full amount back ("¥X 原路退回"), worked out on the phone. Server pays only 50% inside 24 h of start, or hands the order to manual review; its amount and sentence are thrown away | CheinUI/Sources/L13Orders/RefundView.swift:103, :411; CheinUI/Sources/L13Orders/Fixtures.swift:396; App/CheinDataL13OrdersLive.swift:107 | api/ApiRegistrationController.java:393-415 (msg + data); chengyinhub-system/.../service/impl/TeamGroupServiceImpl.java:178-206 (refund ratio) | APP (+SERVER) | After submit show the server's msg and cashRefundAmount/status; before submit stop promising the full amount (server could add a preview figure) |
| 3 | P2 | Search, "shops" tab and merchant lane | Never more than 10 shops, for every tag; no "more" | Core/SearchMapService.swift:17, :164 (JSON body, no pageNum/pageSize); App/MerchantDiscoverView.swift:131 | api/ApiMerchantController.java:565 (startPage reads URL params, default size 10; bare list, no total) | APP | Send pageNum/pageSize as query params and add load-more (or server returns a total) |
| 4 | P2 | My favorites, posts, unsave | Every unsave fails ("取消收藏失败"); the post comes back | Core/ProfileFavoriteRemoval.swift:95; App/CheinDataL02DiscoverSocialLive.swift:202 | api/ApiCreativeSquareController.java:97 (old bookmark answers 410); api/ApiCommunityPostController.java:133 (DELETE v1 actions) | APP | Unsave v1 posts with DELETE api/v1/community/posts/{id}/actions/BOOKMARK (client exists: Core/SquareCommunityActionAccess.swift:41) |
| 5 | P2 | Profile edit, work pictures | With 2+ pictures the page shows one broken picture | App/CheinDataL15AccountProfileLive.swift:177 (splits on ",") | chengyinhub-framework or admin AppMediaReferenceGuard.java:86-90 (stores joined with ";") | APP | Split casePics on ";" and "," (Core/ProfileCasePortfolio.swift:11 already does) |
| 6 | P2 | Referral record | Invitees after #50 never load (and after #100 are skipped) | Core/SocialAccountService.swift:43; App/CheinDataL16GrowthLive.swift:186 | chengyinhub-common/.../utils/PageUtils.java:23 (page capped at 50); api/ApiUmsMemberController.java:516 | APP | Send pageSize 50, or count rows received against total |
| 7 | P2 | Referral record, reward per invitee | Players with 50+ point rows see "未同步" and never see later rewards as earned | Core/SocialAccountService.swift:47, :54, :69 (pageSize 200) | PageUtils.java:23; api/ApiUmsMemberController.java:240 | APP | Use rewardPageSize 50 |
| 8 | P2 | Participants list | Only the first 10 participants show; older ones cannot be seen, edited or deleted | Core/ProfileService.swift:92; Core/ProfileParticipantTransport.swift:27; App/CheinDataL15AccountProfileLive.swift:439 | api/ApiUmsMemberController.java:827 (startPage, default size 10) | APP | Send pageNum/pageSize (≤50) and page on total; allow those fields in the transport |
| 9 | P3 | Sign-up sheet, points row | Always "0 points available"; a ticket that refuses points says "no points" instead | Core/Account.swift:22; App/RegistrationSheetView.swift:1760 | ApiLoginController.java:394 (userInfoView has no `point`) | APP | Read the balance from POST /api/user/info, or server adds `point` to userInfo |
| 10 | P3 | Sign in with Apple, first time | New account always named 城瘾用户; Apple name sent by the app is dropped | Core/AuthChannelService.swift:297 | ApiLoginController.java:974, :1030 | SERVER | Accept givenName/familyName (max 30 chars) for a new account |
| 11 | P3 | WeChat sign-in | "Mini-program account linked" note never shows | Core/WeChatAppAuth.swift:117 | ApiLoginController.java:795-896 (no `linkedMiniProgram`) | SERVER | Send `linkedMiniProgram: true` when matched by unionid/openid |
| 12 | P3 | Set password, send code | "Too soon" / "daily limit" never shown, only "code not sent" | Core/PasswordSignIn.swift:251 | PasswordSignInService.java:121 | SERVER | Pass through the SMS service errorCode |
| 13 | P3 | Settings, signed-in devices | Row hidden although server serves list/revoke/revoke-others | App/CheinDataSignedInDevicesLive.swift:53; Core/SessionDevicesClient.swift:61 | ApiSessionDeviceController.java:34, :41, :53 | APP | Admit the three paths in the reviewed grant (shapes already match) |
| 14 | P3 | Settings, agreement / privacy text | Shows bundled text; server document never read | Core/SettingsIdentityApplications.swift:313 | ApiAgreementController.java:38 | APP | Admit GET /api/agreement/get, fall back to bundled text |
| 15 | P3 | Messages list | Swipe/long-press read, mute, delete missing for live rows, although the server serves all three | CheinUI/Sources/L06Messages/IMListView.swift:443; App/CheinDataL06MessagesLive.swift | ApiImController.java:173, :194, :214 | APP | Add read/mute/delete to the public L06MessagesData and wire them like the chat page |
| 16 | P3 | Official event (V1), "完成" button and roam auto-report | Always fails with "complete the task first / contact the host" | App/OfficialActionViews.swift:389; App/RoamOfficialArrivalSection.swift:205 | api/ApiOfficialEventController.java:193; chengyinhub-system/.../impl/OfficialEventServiceImpl.java:147-152 (no success path) | APP | Hide the V1 complete action and the V1 roam report |
| 17 | P3 | Orders, request refund | The required refund reason never reaches the server | CheinUI/Sources/L13Orders/RefundView.swift:164 | api/ApiRegistrationController.java:393 (`cancelRefund(String id)` only) | APP or SERVER | Drop the reason picker, or add and send a `reason` param |
| 18 | P3 | Publisher pricing, partner merchant address | Address never opens Maps | Core/PublicMerchantHome.swift:65 (`latitude`/`longitude`) | chengyinhub-system/.../domain/vo/PublicMerchantVO.java:38-40 (`locationLat`/`locationLng`) | APP | Decode locationLat/locationLng, keep old names as fallback |
| 19 | P3 | Square post detail | Only the first 50 comments ever show; no "more" | App/CheinDataL02DiscoverSocialLive.swift:52; CheinUI/Sources/L02Discover/Square.swift:410 | api/ApiCommunityPostController.java:147 (cursor, hasMore, nextCursor); ApiCommentController.java:243 | APP | Load more with nextCursor (v1) / pageNum (legacy) |
| 20 | P3 | Search results, topics and activities | At most 12 rows per lane, no page 2; date/price filters only filter those 12 | Core/SearchMapService.swift:150, :172 (pageSize 12); App/CheinDataL02DiscoverLive.swift:122 | api/ApiTopicController.java:2768; api/ApiActivityController.java:191 (both return total) | APP | Keep total per lane and offer "more" |
| 21 | P3 | Own profile, posts | Only the newest 30 posts; no "more" | App/CheinDataL15AccountProfileLive.swift:141; Core/SquareService.swift:14 | api/ApiCommunityPostController.java:107-124 (hasMore, nextCursor) | APP | Add a cursor call to selfPosts, like memberPosts(id:more:) |

## 2. Findings behind closed switches

**Sign-in and account**

- Phone link (`accountLink`) and password sign-in (`passwordSignIn`) are off by default on the server (ApiLoginController.java:134; PasswordSignInService.java:42). Paths and fields match. The app reads `reviewOpen` (Core/AccountPhoneLink.swift:217), which the server never sends; no visible effect today.
- Game problem report: no live sender in release (App/CheinDataL19ReportLive.swift:78). Form fields match ApiSupportController.java:32.

**Messages**

- Group message edit / recall / pin / pins / search: hidden by the app's own "missing" marks (Core/ChinaReviewedRouteCapability.swift:1447, :1449, :1467, :1483), although the server now serves them (ApiImController.java:374-428). Un-flagging alone would not work: the app sends a JSON body (Core/NativeChannelMessageService.swift:54) but the server reads form params `message_id`, `content`; pin/search paths and fields differ (`api/im/pin` vs `/api/im/message/pin`, GET `/api/im/search` vs POST `/api/im/group/search` with `sender_id`, `from_date`, `to_date` as yyyy-MM-dd, `cursor_id`, `size`); answer is ImMessage, not `message_id`/`version`. Server switch `feature.flag.imGroupExtras` is off by default. Also: edits made elsewhere never update the chat (no `after_change_id`, no "edited" marker; App/CheinDataL06MessagesLive.swift:1110, ImGroupExtrasServiceImpl.java:89). Fix in APP.
- DM message requests: server switch `feature.flag.imMessageRequests` is off by default (ImMessageRequestFeatureGate.java:17). Once on, a stranger's message looks like a normal chat, every reply is refused ("accept first", ImSendPolicyServiceImpl.java:118) and there is no accept button: the requests page shows samples only (CheinUI/Sources/L06Messages/U3ImRequestsData.swift:11) and the app never decodes `dmRequest` (Core/MessagingContracts.swift:99). Wire /api/im/dm/* before the flag goes on. Fix in APP.

**Events and sign-up**

- Payment is off in release (Core/ReleaseCommerce.swift:19-31): paid sign-up, /api/registration/pay and /pay/app were not audited in depth. Refund and host-cancel refund are ON (App/ReviewedAreaSwitch.swift:93-104), so they are in the main list.

**Home and search**

- Square composer, "choose mentions": always fails. App asks GET reference-options/MEMBER (Core/SquareWorkspaceService.swift:58); server allows only ACTIVITY, TOPIC, ROUTE, CLUB, POI (CommunityPostServiceImpl.java:60, 400 at :500). Live only when composer write grants are issued. Fix: drop the picker in APP or add member options on SERVER.
- Unified search (server switch `chengyin.search.unified.enabled`, off by default, ApiContentSearchController.java:31): every activity row would say "place to be announced", topics "city theme", posts "public post". App reads addressName/description/topicId (Core/MapSearchPlayerService.swift:160); ContentSearchItemVO.java:12-20 has none of them. Fix in SERVER.

## 3. For the QA audit

- Core/NativeChannelNotificationService.swift:145 sends JSON to /api/im/mute and /read, server reads form params (ApiImController.java:174, :215). Not reachable in release today.
- Core/IMExpandedService.swift:91: read-cursor expects a receipt body that /api/im/read never sends. Dead code (conversation type 5 does not exist on the server).
- App/CheinDataL13OrdersLive.swift:107: any `.responseReceived` from cancel or cancel-refund becomes `.done` (success page) without the server's sentence.
- App/SocialRoamMounts.swift:401: when the first unified-search page fails, nothing shows and there is no retry row.

## 4. Areas checked

- **Sign-in and account**: 33 calls (phone/SMS, Apple, WeChat, password, userInfo, logout, user/info, phone link, deregistration, consents, usage records, agreement, devices, push token, support tickets). Not checked: support ticket answer fields (server switch off); US +1 phone flag; /api/login/code (mini-program only). Push token register/revoke has no server route, but the app refuses it itself (Core/DevicePushTokenUpload.swift:17); not a finding.
- **Messages**: 28 calls (conversations, messages with cursor and after_id, send, send-receipt, read, mute, delete, unread-total, start, block, unblock, report, polls, image upload, edit/recall/pin/unpin, group pins/search, dm/*, audit detail). Core calls match on params, form encoding, answer keys and dates. Friends, channels, chain, check-in, appeals, audit-log, roles, webhooks, voice/video/file are correctly flagged missing (no server controller). Not checked: age gate on /api/im/start; community notifications; legacy MessagingHistoryView.
- **Events and sign-up**: 38 calls (activity list/info/cancel_preview/cancel; registration quote/create/info/list/cancel/cancel-refund/explore-completion; consents; club event waitlist status/join/cancel; coupon usability; official events, signup, complete, arrivals, my-events, active-for-roam, v2 party inbox/actions, organizer invites, commands, attendance, publish-check). Reviews, people, add-to-calendar and ticket rows make no server call. Not checked: pay routes (closed); merchant redemption; organizer publishing of official events (skimmed). Small gaps not reported: quote has no promoDiscountYuan (fallback is right); ticket description has no server source.
- **Home and search**: about 40 calls (banner, category, template homeData/list/info, topic-template, topic list, activity list streams, club list, merchant list and public-home, map nearby/geocode/place-search/weather, city nodes, unified search, config/features, comments, v1 community feeds/posts/comments/me/reference-options/drafts/guidelines, presence visibility). Festival, retention, author funnel, welcome screen and public map layers have no server controller and the app hides them correctly. Not checked: field-by-field topic/activity/club summary decoding; legacy creative-square detail; square write bodies; club/my decoding.
- **Profile and settings**: about 45 calls (user info/update/public-info/profile review, follows, participants, badge and medal walls, favorites, coupons, invoices, blocked users, privacy analytics, exploration export, platform pass and product orders, gift claim, referral token, uploads, invite list, points and balance lists, author feeds). Correctly hidden: live-activity token (no server route), member attributes/titles, privacy data copy, deregister result. Not checked: notification preferences; marketing and home-city consent routes; nickname check bodies; invoice fields one by one. Not verified: topic favorite seed reads like_list with pageSize 200 (App/TopicFavoriteHost.swift:23), server caps at 50; effect on older liked topics not proven.
